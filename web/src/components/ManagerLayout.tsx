import type { ReactNode } from "react";
import { useState } from "react";
import { useAuth } from "../auth/AuthContext";
import { BrandLogo } from "./BrandLogo";
import { ManagerUserMenu, ProfileModal } from "./ManagerUserMenu";

export type ManagerPage = "dashboard" | "manage-accounts";

interface ManagerLayoutProps {
  currentPage: ManagerPage;
  onNavigate: (page: ManagerPage) => void;
  onRefresh?: () => void;
  children: ReactNode;
}

export function ManagerLayout({ currentPage, onNavigate, onRefresh, children }: ManagerLayoutProps) {
  const { user, accessToken, logout, refreshProfile } = useAuth();
  const [showProfile, setShowProfile] = useState(false);

  return (
    <div className="dashboard gradient-bg">
      <header className="topbar">
        <div className="topbar-shine" aria-hidden="true" />
        <div className="topbar-inner">
          <button type="button" className="topbar-brand topbar-brand--link" onClick={() => onNavigate("dashboard")}>
            <BrandLogo layout="inline" />
            <div className="topbar-meta">
              <span className="topbar-badge">Manager Portal</span>
              <p className="topbar-tagline">Field executive operations &amp; account control</p>
            </div>
          </button>

          <div className="topbar-actions">
            {user && (
              <ManagerUserMenu
                user={user}
                currentPage={currentPage}
                onProfile={() => setShowProfile(true)}
                onManageAccounts={() => onNavigate("manage-accounts")}
                onDashboard={() => onNavigate("dashboard")}
                onRefresh={() => onRefresh?.()}
                onLogout={() => void logout()}
              />
            )}
          </div>
        </div>
      </header>

      <main className="content page-container">{children}</main>

      {showProfile && user && accessToken && (
        <ProfileModal
          user={user}
          accessToken={accessToken}
          onClose={() => setShowProfile(false)}
          onPhotoUpdated={() => {
            void refreshProfile();
          }}
        />
      )}
    </div>
  );
}
