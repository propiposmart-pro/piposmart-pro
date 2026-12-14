package service

import (
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"piposmart/internal/model"
	"piposmart/internal/utils"
	"strings"
	"time"

	"github.com/google/uuid"
	"gorm.io/datatypes"
	"gorm.io/gorm"
)

type FeatureRequestService struct{ db *gorm.DB }

type FeatureRequestItem struct {
	model.FeatureRequest
	VoteCount         int64                            `json:"vote_count"`
	HasVoted          bool                             `json:"has_voted"`
	IsMine            bool                             `json:"is_mine"`
	Attachments       []model.FeatureRequestAttachment `json:"attachments"`
	Replies           []model.FeatureRequestReply      `json:"replies"`
	AwaitingAdmin     bool                             `json:"awaiting_admin"`
	ConversationState string                           `json:"conversation_state"`
}

type FeatureRequestPage struct {
	Items      []FeatureRequestItem `json:"items"`
	Page       int                  `json:"page"`
	Limit      int                  `json:"limit"`
	Total      int64                `json:"total"`
	TotalPages int                  `json:"total_pages"`
}

type FeatureRequestAdminFilter struct {
	Status, Visibility, Sort, Search, Scope string
	Page, Limit                             int
	IncludeDeleted                          bool
}

func NewFeatureRequestService(db *gorm.DB) *FeatureRequestService {
	return &FeatureRequestService{db: db}
}

func (s *FeatureRequestService) List(actorID, actorType, status, sortBy, search string) ([]FeatureRequestItem, error) {
	page, err := s.ListPage(actorID, actorType, FeatureRequestAdminFilter{Status: status, Sort: sortBy, Search: search, Scope: "public", Page: 1, Limit: 500})
	if err != nil {
		return nil, err
	}
	return page.Items, err
}

func publicConversationState(replies []model.FeatureRequestReply) (string, bool) {
	for i := len(replies) - 1; i >= 0; i-- {
		if !replies[i].IsPublic {
			continue
		}
		if replies[i].AuthorType == "ADMIN" {
			return "AWAITING_OWNER", false
		}
		return "AWAITING_ADMIN", true
	}
	return "NO_REPLY", false
}

func sanitizePublicFeatureRequest(request model.FeatureRequest) model.FeatureRequest {
	request.OutletID = ""
	request.CreatorID = ""
	request.CreatorType = ""
	request.ModerationReason = ""
	request.ModerationUpdatedAt = nil
	request.DeletedBy = ""
	request.DeletionReason = ""
	return request
}

func (s *FeatureRequestService) ListPage(actorID, actorType string, filter FeatureRequestAdminFilter) (*FeatureRequestPage, error) {
	var requests []model.FeatureRequest
	query := s.db.Model(&model.FeatureRequest{})
	if filter.IncludeDeleted {
		query = query.Unscoped()
	}
	if filter.Scope == "mine" {
		query = query.Where("fr_creator_id = ? AND fr_creator_type = ?", actorID, actorType)
	} else if filter.Scope != "admin" {
		query = query.Where("fr_visibility = ?", model.FeatureRequestVisibilityPublic)
	}
	if status := strings.TrimSpace(strings.ToUpper(filter.Status)); status != "" && status != "ALL" {
		query = query.Where("fr_status = ?", status)
	}
	if visibility := strings.TrimSpace(strings.ToUpper(filter.Visibility)); visibility != "" && visibility != "ALL" {
		query = query.Where("fr_visibility = ?", visibility)
	}
	if search := strings.TrimSpace(filter.Search); search != "" {
		like := "%" + search + "%"
		query = query.Where("fr_title LIKE ? OR fr_description LIKE ? OR fr_creator_name LIKE ?", like, like, like)
	}
	query = query.Order("fr_is_pinned DESC")
	if filter.Sort == "newest" {
		query = query.Order("fr_created_at DESC")
	} else {
		query = query.Order("(SELECT COUNT(*) FROM ac_feature_request_votes WHERE frv_request_id = ac_feature_requests.fr_id) DESC").Order("fr_created_at DESC")
	}
	if filter.Page < 1 {
		filter.Page = 1
	}
	if filter.Limit < 1 {
		filter.Limit = 20
	}
	if filter.Limit > 100 {
		filter.Limit = 100
	}
	var total int64
	if err := query.Count(&total).Error; err != nil {
		return nil, err
	}
	query = query.Offset((filter.Page - 1) * filter.Limit).Limit(filter.Limit)
	if err := query.Find(&requests).Error; err != nil {
		return nil, err
	}
	items, err := s.hydrate(requests, actorID, actorType, filter.Scope == "admin")
	if err != nil {
		return nil, err
	}
	return &FeatureRequestPage{Items: items, Page: filter.Page, Limit: filter.Limit, Total: total, TotalPages: int(math.Ceil(float64(total) / float64(filter.Limit)))}, nil
}

func (s *FeatureRequestService) hydrate(requests []model.FeatureRequest, actorID, actorType string, includeInternal bool) ([]FeatureRequestItem, error) {
	items := make([]FeatureRequestItem, len(requests))
	if len(requests) == 0 {
		return items, nil
	}
	ids := make([]string, len(requests))
	for i, r := range requests {
		ids[i] = r.ID
	}
	type countRow struct {
		ID    string `gorm:"column:id"`
		Count int64  `gorm:"column:count"`
	}
	var counts []countRow
	if err := s.db.Model(&model.FeatureRequestVote{}).Select("frv_request_id id, COUNT(*) count").Where("frv_request_id IN ?", ids).Group("frv_request_id").Scan(&counts).Error; err != nil {
		return nil, err
	}
	countMap := map[string]int64{}
	for _, v := range counts {
		countMap[v.ID] = v.Count
	}
	voted := map[string]bool{}
	if actorID != "" {
		var voteIDs []string
		if err := s.db.Model(&model.FeatureRequestVote{}).Where("frv_request_id IN ? AND frv_voter_id=? AND frv_voter_type=?", ids, actorID, actorType).Pluck("frv_request_id", &voteIDs).Error; err != nil {
			return nil, err
		}
		for _, id := range voteIDs {
			voted[id] = true
		}
	}
	var attachments []model.FeatureRequestAttachment
	if err := s.db.Where("fra_request_id IN ?", ids).Order("fra_created_at ASC").Find(&attachments).Error; err != nil {
		return nil, err
	}
	attMap := map[string][]model.FeatureRequestAttachment{}
	for _, a := range attachments {
		attMap[a.FeatureRequestID] = append(attMap[a.FeatureRequestID], a)
	}
	var replies []model.FeatureRequestReply
	rq := s.db.Where("frr_request_id IN ?", ids)
	if !includeInternal {
		rq = rq.Where("frr_is_public = ?", true)
	}
	if err := rq.Order("frr_created_at ASC").Find(&replies).Error; err != nil {
		return nil, err
	}
	if !includeInternal {
		for i := range replies {
			replies[i].AuthorID = ""
		}
	}
	replyMap := map[string][]model.FeatureRequestReply{}
	for _, r := range replies {
		replyMap[r.FeatureRequestID] = append(replyMap[r.FeatureRequestID], r)
	}
	for i, r := range requests {
		isMine := actorID != "" && r.CreatorID == actorID && r.CreatorType == actorType
		state, awaitingAdmin := publicConversationState(replyMap[r.ID])
		if !includeInternal {
			r = sanitizePublicFeatureRequest(r)
		}
		items[i] = FeatureRequestItem{FeatureRequest: r, VoteCount: countMap[r.ID], HasVoted: voted[r.ID], IsMine: isMine, Attachments: attMap[r.ID], Replies: replyMap[r.ID], AwaitingAdmin: awaitingAdmin, ConversationState: state}
	}
	return items, nil
}

func (s *FeatureRequestService) Create(actorID, actorType, outletID, title, description string) (*FeatureRequestItem, error) {
	title, description = strings.TrimSpace(title), strings.TrimSpace(description)
	if len([]rune(title)) < 5 || len([]rune(title)) > 120 {
		return nil, errors.New("judul harus 5–120 karakter")
	}
	if len([]rune(description)) < 10 || len([]rune(description)) > 1500 {
		return nil, errors.New("penjelasan harus 10–1500 karakter")
	}
	creatorName := "Pengguna Piposmart Pro"
	if outletID != "" {
		var outlet model.Outlet
		if err := s.db.Select("ot_nama").Where("ot_id = ?", outletID).First(&outlet).Error; err == nil && strings.TrimSpace(outlet.Nama) != "" {
			creatorName = outlet.Nama
		}
	}
	request := model.FeatureRequest{ID: uuid.NewString(), OutletID: outletID, CreatorID: actorID, CreatorType: actorType, CreatorName: creatorName, Title: title, Description: description, Status: model.FeatureRequestStatusSubmitted, Visibility: model.FeatureRequestVisibilityPending, VotingEnabled: true}
	if err := s.db.Create(&request).Error; err != nil {
		return nil, err
	}
	return &FeatureRequestItem{FeatureRequest: sanitizePublicFeatureRequest(request), IsMine: true, Attachments: []model.FeatureRequestAttachment{}}, nil
}

func (s *FeatureRequestService) Get(id, actorID, actorType string) (*FeatureRequestItem, error) {
	var request model.FeatureRequest
	if err := s.db.First(&request, "fr_id = ?", id).Error; err != nil {
		return nil, errors.New("usulan fitur tidak ditemukan")
	}
	if request.Visibility != model.FeatureRequestVisibilityPublic && (request.CreatorID != actorID || request.CreatorType != actorType) {
		return nil, errors.New("usulan fitur tidak ditemukan")
	}
	items, err := s.hydrate([]model.FeatureRequest{request}, actorID, actorType, false)
	if err != nil {
		return nil, err
	}
	if len(items) > 0 {
		return &items[0], nil
	}
	return nil, errors.New("usulan fitur tidak ditemukan")
}

func (s *FeatureRequestService) Update(id, actorID, actorType, title, description string) error {
	var request model.FeatureRequest
	if err := s.db.First(&request, "fr_id = ?", id).Error; err != nil {
		return errors.New("usulan fitur tidak ditemukan")
	}
	if request.CreatorID != actorID || request.CreatorType != actorType {
		return errors.New("hanya pembuat usulan yang dapat mengedit")
	}
	if request.Status != model.FeatureRequestStatusSubmitted {
		return errors.New("usulan hanya dapat diedit selama masih berstatus Diajukan")
	}
	title, description = strings.TrimSpace(title), strings.TrimSpace(description)
	if len([]rune(title)) < 5 || len([]rune(title)) > 120 {
		return errors.New("judul harus 5–120 karakter")
	}
	if len([]rune(description)) < 10 || len([]rune(description)) > 1500 {
		return errors.New("penjelasan harus 10–1500 karakter")
	}
	return s.db.Model(&request).Updates(map[string]interface{}{"fr_title": title, "fr_description": description}).Error
}

func (s *FeatureRequestService) AddAttachment(requestID, actorID, actorType, fileURL string) (*model.FeatureRequestAttachment, error) {
	var request model.FeatureRequest
	if err := s.db.First(&request, "fr_id = ?", requestID).Error; err != nil {
		return nil, errors.New("usulan fitur tidak ditemukan")
	}
	if request.CreatorID != actorID || request.CreatorType != actorType {
		return nil, errors.New("hanya pembuat usulan yang dapat menambah lampiran")
	}
	if request.Status != model.FeatureRequestStatusSubmitted {
		return nil, errors.New("lampiran hanya dapat diubah selama status Diajukan")
	}
	var count int64
	s.db.Model(&model.FeatureRequestAttachment{}).Where("fra_request_id = ?", requestID).Count(&count)
	if count >= 3 {
		return nil, errors.New("maksimal 3 lampiran per usulan")
	}
	attachment := model.FeatureRequestAttachment{ID: uuid.NewString(), FeatureRequestID: requestID, FileURL: fileURL}
	if err := s.db.Create(&attachment).Error; err != nil {
		return nil, err
	}
	return &attachment, nil
}

func (s *FeatureRequestService) DeleteAttachment(requestID, attachmentID, actorID, actorType string) error {
	var request model.FeatureRequest
	if err := s.db.First(&request, "fr_id = ?", requestID).Error; err != nil {
		return errors.New("usulan fitur tidak ditemukan")
	}
	if request.CreatorID != actorID || request.CreatorType != actorType {
		return errors.New("hanya pembuat usulan yang dapat menghapus lampiran")
	}
	if request.Status != model.FeatureRequestStatusSubmitted {
		return errors.New("lampiran hanya dapat diubah selama status Diajukan")
	}
	result := s.db.Where("fra_id = ? AND fra_request_id = ?", attachmentID, requestID).Delete(&model.FeatureRequestAttachment{})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return errors.New("lampiran tidak ditemukan")
	}
	return nil
}

func (s *FeatureRequestService) ToggleVote(requestID, actorID, actorType string) (bool, int64, error) {
	var request model.FeatureRequest
	if err := s.db.First(&request, "fr_id = ?", requestID).Error; err != nil {
		return false, 0, errors.New("usulan fitur tidak ditemukan")
	}
	if request.Visibility != model.FeatureRequestVisibilityPublic || !request.VotingEnabled {
		return false, 0, errors.New("voting untuk usulan ini tidak tersedia")
	}
	voted := false
	err := s.db.Transaction(func(tx *gorm.DB) error {
		var vote model.FeatureRequestVote
		err := tx.Where("frv_request_id = ? AND frv_voter_id = ? AND frv_voter_type = ?", requestID, actorID, actorType).First(&vote).Error
		if err == nil {
			return tx.Delete(&vote).Error
		}
		if !errors.Is(err, gorm.ErrRecordNotFound) {
			return err
		}
		voted = true
		return tx.Create(&model.FeatureRequestVote{ID: uuid.NewString(), FeatureRequestID: requestID, VoterID: actorID, VoterType: actorType}).Error
	})
	if err != nil {
		return false, 0, err
	}
	var count int64
	s.db.Model(&model.FeatureRequestVote{}).Where("frv_request_id = ?", requestID).Count(&count)
	return voted, count, nil
}

func (s *FeatureRequestService) AdminGet(id string) (*FeatureRequestItem, []model.FeatureRequestAudit, error) {
	var request model.FeatureRequest
	if err := s.db.Unscoped().First(&request, "fr_id = ?", id).Error; err != nil {
		return nil, nil, errors.New("usulan fitur tidak ditemukan")
	}
	items, err := s.hydrate([]model.FeatureRequest{request}, "", "", true)
	if err != nil {
		return nil, nil, err
	}
	var audits []model.FeatureRequestAudit
	if err := s.db.Where("fraudit_request_id = ?", id).Order("fraudit_created_at DESC").Find(&audits).Error; err != nil {
		return nil, nil, err
	}
	return &items[0], audits, nil
}

func (s *FeatureRequestService) audit(tx *gorm.DB, id, action, actor, reason string, metadata interface{}) error {
	return s.auditAs(tx, id, action, actor, "ADMIN", reason, metadata)
}

func (s *FeatureRequestService) auditAs(tx *gorm.DB, id, action, actor, actorType, reason string, metadata interface{}) error {
	b, _ := json.Marshal(metadata)
	audit := newFeatureRequestAudit(id, action, actor, actorType, reason, b)
	return tx.Create(&audit).Error
}

func newFeatureRequestAudit(id, action, actor, actorType, reason string, metadata datatypes.JSON) model.FeatureRequestAudit {
	return model.FeatureRequestAudit{ID: uuid.NewString(), FeatureRequestID: id, Action: action, ActorID: actor, ActorType: actorType, Reason: strings.TrimSpace(reason), Metadata: metadata}
}

func (s *FeatureRequestService) Moderate(id, actor, visibility, reason string, pinned, voting *bool) error {
	visibility = strings.ToUpper(strings.TrimSpace(visibility))
	valid := map[string]bool{"": true, model.FeatureRequestVisibilityPending: true, model.FeatureRequestVisibilityPublic: true, model.FeatureRequestVisibilityHidden: true, model.FeatureRequestVisibilityArchived: true}
	if !valid[visibility] {
		return errors.New("visibilitas tidak valid")
	}
	return s.db.Transaction(func(tx *gorm.DB) error {
		var r model.FeatureRequest
		if err := tx.Unscoped().First(&r, "fr_id = ?", id).Error; err != nil {
			return errors.New("usulan fitur tidak ditemukan")
		}
		updates := map[string]interface{}{"fr_moderation_reason": strings.TrimSpace(reason), "fr_moderation_updated_at": time.Now()}
		if visibility != "" {
			updates["fr_visibility"] = visibility
		}
		if pinned != nil {
			updates["fr_is_pinned"] = *pinned
		}
		if voting != nil {
			updates["fr_voting_enabled"] = *voting
		}
		if err := tx.Model(&r).Updates(updates).Error; err != nil {
			return err
		}
		if err := s.audit(tx, id, "MODERATE", actor, reason, updates); err != nil {
			return err
		}
		if visibility != "" && visibility != model.FeatureRequestVisibilityPending {
			message := "Usulanmu telah ditinjau oleh tim Piposmart Pro."
			if reason != "" {
				message = reason
			}
			return s.notify(tx, &r, "Usulan fitur telah ditinjau", message)
		}
		return nil
	})
}

func (s *FeatureRequestService) AddReply(id, actor, body string, isPublic bool) (*model.FeatureRequestReply, error) {
	body = strings.TrimSpace(body)
	if len([]rune(body)) < 2 {
		return nil, errors.New("jawaban terlalu singkat")
	}
	var r model.FeatureRequest
	if err := s.db.Unscoped().First(&r, "fr_id = ?", id).Error; err != nil {
		return nil, errors.New("usulan fitur tidak ditemukan")
	}
	reply := &model.FeatureRequestReply{ID: uuid.NewString(), FeatureRequestID: id, AuthorID: actor, AuthorType: "ADMIN", AuthorName: "Tim Piposmart Pro", Body: body, IsPublic: isPublic}
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Create(reply).Error; err != nil {
			return err
		}
		if isPublic {
			tx.Model(&r).Update("fr_admin_note", body)
			if err := s.notify(tx, &r, "Jawaban baru untuk usulanmu", body); err != nil {
				return err
			}
		}
		return s.audit(tx, id, "REPLY", actor, "", map[string]interface{}{"is_public": isPublic})
	})
	return reply, err
}

func (s *FeatureRequestService) AddOwnerReply(id, actorID, actorType, body string) (*model.FeatureRequestReply, error) {
	body = strings.TrimSpace(body)
	if err := validateOwnerReply(body); err != nil {
		return nil, err
	}
	var request model.FeatureRequest
	if err := s.db.First(&request, "fr_id = ?", id).Error; err != nil {
		return nil, errors.New("usulan fitur tidak ditemukan")
	}
	if err := validateOwnerReplyAccess(request, actorID, actorType); err != nil {
		return nil, err
	}
	reply := &model.FeatureRequestReply{ID: uuid.NewString(), FeatureRequestID: id, AuthorID: actorID, AuthorType: actorType, AuthorName: request.CreatorName, Body: body, IsPublic: true}
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Create(reply).Error; err != nil {
			return err
		}
		return s.auditAs(tx, id, "OWNER_REPLY", actorID, actorType, "", map[string]string{"actor_type": actorType})
	})
	if err == nil {
		reply.AuthorID = ""
	}
	return reply, err
}

func validateOwnerReply(body string) error {
	if len([]rune(strings.TrimSpace(body))) < 2 || len([]rune(strings.TrimSpace(body))) > 1500 {
		return errors.New("balasan harus 2–1500 karakter")
	}
	return nil
}

func validateOwnerReplyAccess(request model.FeatureRequest, actorID, actorType string) error {
	if request.CreatorID != actorID || request.CreatorType != actorType {
		return errors.New("hanya pembuat usulan yang dapat membalas")
	}
	if request.Visibility == model.FeatureRequestVisibilityArchived || request.DuplicateOfID != nil {
		return errors.New("percakapan usulan ini sudah ditutup")
	}
	return nil
}

func (s *FeatureRequestService) notify(tx *gorm.DB, request *model.FeatureRequest, title, message string) error {
	if request.OutletID == "" {
		return nil
	}
	payload, _ := json.Marshal(map[string]interface{}{"request_id": request.ID, "notification_type": "FEATURE_REQUEST_UPDATE"})
	id := utils.GenNotifID()
	if err := tx.Create(&model.NotifMaster{ID: id, Kategori: "FEATURE_REQUEST", Judul: title, Pesan: message, Type: "feature_request", Payload: datatypes.JSON(payload), CTALabel: "Lihat Usulan", Source: "SYSTEM", UserUpdate: "SYSTEM"}).Error; err != nil {
		return err
	}
	return tx.Create(&model.NotifReceiver{MasterID: id, OutletID: request.OutletID, RecipientActorID: request.CreatorID, RecipientActorType: request.CreatorType, Status: 0}).Error
}

func (s *FeatureRequestService) SoftDelete(id, actor, reason string) error {
	return s.db.Transaction(func(tx *gorm.DB) error {
		var r model.FeatureRequest
		if err := tx.First(&r, "fr_id = ?", id).Error; err != nil {
			return errors.New("usulan fitur tidak ditemukan")
		}
		if err := tx.Model(&r).Updates(map[string]interface{}{"fr_deleted_by": actor, "fr_deletion_reason": strings.TrimSpace(reason)}).Error; err != nil {
			return err
		}
		if err := s.audit(tx, id, "DELETE", actor, reason, nil); err != nil {
			return err
		}
		return tx.Delete(&r).Error
	})
}
func (s *FeatureRequestService) Restore(id, actor string) error {
	return s.db.Transaction(func(tx *gorm.DB) error {
		var r model.FeatureRequest
		if err := tx.Unscoped().First(&r, "fr_id = ?", id).Error; err != nil {
			return errors.New("usulan fitur tidak ditemukan")
		}
		if err := tx.Unscoped().Model(&r).Updates(map[string]interface{}{"fr_deleted_at": nil, "fr_deleted_by": "", "fr_deletion_reason": ""}).Error; err != nil {
			return err
		}
		return s.audit(tx, id, "RESTORE", actor, "", nil)
	})
}
func (s *FeatureRequestService) Merge(id, targetID, actor, reason string) error {
	if id == targetID {
		return errors.New("usulan duplikat harus berbeda")
	}
	var target model.FeatureRequest
	if err := s.db.First(&target, "fr_id = ?", targetID).Error; err != nil {
		return errors.New("usulan tujuan tidak ditemukan")
	}
	return s.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Model(&model.FeatureRequest{}).Where("fr_id = ?", id).Updates(map[string]interface{}{"fr_duplicate_of_id": targetID, "fr_visibility": model.FeatureRequestVisibilityArchived, "fr_moderation_reason": reason}).Error; err != nil {
			return err
		}
		return s.audit(tx, id, "MERGE", actor, reason, map[string]string{"duplicate_of_id": targetID})
	})
}
func (s *FeatureRequestService) Bulk(ids []string, action, value, actor, reason string) error {
	if len(ids) == 0 || len(ids) > 100 {
		return errors.New("pilih 1–100 usulan")
	}
	return s.db.Transaction(func(tx *gorm.DB) error {
		for _, id := range ids {
			switch strings.ToUpper(action) {
			case "VISIBILITY":
				if err := tx.Model(&model.FeatureRequest{}).Where("fr_id = ?", id).Update("fr_visibility", strings.ToUpper(value)).Error; err != nil {
					return err
				}
			case "PIN":
				if err := tx.Model(&model.FeatureRequest{}).Where("fr_id = ?", id).Update("fr_is_pinned", value == "true").Error; err != nil {
					return err
				}
			case "DELETE":
				if err := tx.Where("fr_id = ?", id).Delete(&model.FeatureRequest{}).Error; err != nil {
					return err
				}
			default:
				return fmt.Errorf("aksi bulk tidak didukung")
			}
			if err := s.audit(tx, id, "BULK_"+strings.ToUpper(action), actor, reason, map[string]string{"value": value}); err != nil {
				return err
			}
		}
		return nil
	})
}

func (s *FeatureRequestService) UpdateStatus(id, status, note, actor string) error {
	status = strings.ToUpper(strings.TrimSpace(status))
	valid := map[string]bool{model.FeatureRequestStatusSubmitted: true, model.FeatureRequestStatusUnderReview: true, model.FeatureRequestStatusInProgress: true, model.FeatureRequestStatusCompleted: true, model.FeatureRequestStatusNotPlanned: true}
	if !valid[status] {
		return errors.New("status usulan tidak valid")
	}
	now := time.Now()
	return s.db.Transaction(func(tx *gorm.DB) error {
		var request model.FeatureRequest
		if err := tx.First(&request, "fr_id = ?", id).Error; err != nil {
			return errors.New("usulan fitur tidak ditemukan")
		}
		updates := map[string]interface{}{"fr_status": status, "fr_admin_note": strings.TrimSpace(note), "fr_status_updated_at": now}
		if err := tx.Model(&request).Updates(updates).Error; err != nil {
			return err
		}
		if err := s.audit(tx, id, "STATUS", actor, note, map[string]string{"status": status}); err != nil {
			return err
		}
		return s.notify(tx, &request, "Status usulan diperbarui", fmt.Sprintf("Usulan “%s” sekarang berstatus %s.", request.Title, status))
	})
}
