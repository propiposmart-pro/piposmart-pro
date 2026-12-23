import {
  LayoutGrid,
  Users,
  Store,
  Ticket,
  Coins,
  UserCircle,
  Settings,
  Repeat,
  FileText,
  Wrench,
  Wallet2,
  Package,
  ShieldCheck,
  Megaphone,
  ShieldAlert,
  BarChart2,
  Zap,
  GitBranch,
  BookOpen,
  MessageSquareWarning,
  Trash2,
  Receipt,
  Sparkles,
  Target,
  Lightbulb,
  PiggyBank,
  BadgeDollarSign,
} from "lucide-react";

export interface MenuItem {
  label: string;
  href: string;
  icon: React.ElementType;
  /** Kunci modul untuk permission check (harus cocok dengan key di permissions JSON) */
  module: string;
  /** Jika true, item ini hanya tampil untuk akun admin penuh */
  masterOnly?: boolean;
}

export interface MenuGroup {
  group: string;
  items: MenuItem[];
}

export const adminMenus: MenuGroup[] = [
  {
    group: "Pemantauan",
    items: [
      { label: "Pusat Kontrol",     href: "/",          icon: LayoutGrid, module: "dashboard" },
      { label: "Analisis & Laporan", href: "/analytics", icon: BarChart2,  module: "analytics" },
      { label: "AI Analyst",         href: "/ai-analyst", icon: Sparkles,   module: "dashboard", masterOnly: true },
      { label: "Target Sales",       href: "/sales-targets", icon: Target,  module: "dashboard" },
      { label: "Riwayat Transaksi", href: "/transactions", icon: Receipt, module: "dashboard" },
      { label: "Request Fitur", href: "/feature-requests", icon: Lightbulb, module: "dashboard" },
      { label: "Chat CS", href: "/support-chat", icon: MessageSquareWarning, module: "support-chat" },
    ],
  },
  {
    group: "Ekosistem Bisnis",
    items: [
      { label: "Direktori Outlet", href: "/tenants",   icon: Store,       module: "tenants" },
      { label: "Pemilik Usaha",    href: "/users",     icon: UserCircle,  module: "users" },
      { label: "Database Pelanggan", href: "/customers", icon: Users,       module: "customers" },
    ],
  },
  {
    group: "Keuangan & Pendapatan",
    items: [
      { label: "Membership Outlet", href: "/memberships",  icon: ShieldCheck, module: "subscriptions" },
      { label: "Pendapatan Membership", href: "/membership-revenue", icon: BarChart2, module: "subscriptions" },
      { label: "Verifikasi Pembayaran", href: "/payment-orders", icon: ShieldCheck, module: "subscriptions" },
      { label: "Rekening Transfer", href: "/bank-accounts", icon: Wallet2, module: "subscriptions" },
      { label: "Saldo Owner", href: "/wallets", icon: PiggyBank, module: "subscriptions" },
      { label: "Paket Top Up", href: "/topup-packages", icon: BadgeDollarSign, module: "subscriptions" },
      { label: "Paket Membership",  href: "/plans",        icon: Package,     module: "packages" },
      { label: "QRIS Nobu Finance", href: "/nobu-finance", icon: Wallet2,     module: "finance" },
    ],
  },
  {
    group: "Pertumbuhan & Pemasaran",
    items: [
      { label: "Siaran Notifikasi",  href: "/notifications", icon: Megaphone, module: "notifications" },
      { label: "Log OTP",            href: "/otp-logs",      icon: MessageSquareWarning, module: "notifications" },
      { label: "Konten & Banner",    href: "/content",       icon: Repeat,    module: "content" },
      { label: "Tutorial",           href: "/tutorials",     icon: BookOpen,  module: "tutorials" },
    ],
  },
  {
    group: "Konfigurasi",
    items: [
      { label: "Syarat & Privasi",    href: "/legal",    icon: FileText, module: "legal" },
      { label: "Pengaturan Umum",  href: "/settings", icon: Settings, module: "settings" },
      { label: "Sistem Pemulihan",       href: "/fixer",    icon: Wrench,   module: "fixer" },
    ],
  },
  {
    group: "Kontrol Akses",
    items: [
      {
        label: "Manajemen Admin",
        href: "/admin-management",
        icon: ShieldAlert,
        module: "admin-management",
        masterOnly: true,
      },
      {
        label: "Pengaturan Sistem",
        href: "/system-settings",
        icon: ShieldCheck,
        module: "admin-management",
        masterOnly: true,
      },
      {
        label: "Histori Hapus Akun",
        href: "/account-deletions",
        icon: Trash2,
        module: "account-deletions",
      },
    ],
  },
];
