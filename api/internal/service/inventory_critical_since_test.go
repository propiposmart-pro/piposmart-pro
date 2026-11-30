package service

import (
	"piposmart/internal/model"
	"testing"
)

func TestInventoryMovementEnteredCurrentCriticalState(t *testing.T) {
	tests := []struct {
		name     string
		item     model.InventoryItem
		movement model.InventoryStockMovement
		want     bool
	}{
		{
			name:     "enters out of stock",
			item:     model.InventoryItem{Stock: 0, MinimumStock: 5},
			movement: model.InventoryStockMovement{StockBefore: 2, StockAfter: 0},
			want:     true,
		},
		{
			name:     "stays out of stock",
			item:     model.InventoryItem{Stock: 0, MinimumStock: 5},
			movement: model.InventoryStockMovement{StockBefore: 0, StockAfter: 0},
			want:     false,
		},
		{
			name:     "enters low stock from safe",
			item:     model.InventoryItem{Stock: 3, MinimumStock: 5},
			movement: model.InventoryStockMovement{StockBefore: 8, StockAfter: 3},
			want:     true,
		},
		{
			name:     "enters low stock from empty",
			item:     model.InventoryItem{Stock: 3, MinimumStock: 5},
			movement: model.InventoryStockMovement{StockBefore: 0, StockAfter: 3},
			want:     true,
		},
		{
			name:     "stays low stock",
			item:     model.InventoryItem{Stock: 2, MinimumStock: 5},
			movement: model.InventoryStockMovement{StockBefore: 3, StockAfter: 2},
			want:     false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := inventoryMovementEnteredCurrentCriticalState(tt.item, tt.movement); got != tt.want {
				t.Fatalf("inventoryMovementEnteredCurrentCriticalState() = %v, want %v", got, tt.want)
			}
		})
	}
}
