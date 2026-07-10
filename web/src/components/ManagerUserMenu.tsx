import { useEffect, useRef, useState } from "react";
import type { UserProfile } from "../types";

import type { ManagerPage } from "./ManagerLayout";

interface ManagerUserMenuProps {
  user: UserProfile;
  currentPage?: ManagerPage;
  onProfile: () => void;
  onManageAccounts: () => void;
  onDashboard: () => void;
  onRefresh: () => void;
  onLogout: () => void;
}

function getInitials(name: string) {
  return name
    .split(" ")
    .map((part) => part[0])
    .join("")
    .slice(0, 2)
    .toUpperCase();
}

function formatRole(role: string) {
  return role.replace("_", " ").replace(/\b\w/g, (char) => char.toUpperCase());
}

export function ManagerUserMenu({
  user,
  currentPage,
  onProfile,
  onManageAccounts,
  onDashboard,
  onRefresh,
  onLogout,
}: ManagerUserMenuProps) {
  const [open, setOpen] = useState(false);
  const [moreOpen, setMoreOpen] = useState(false);
  const menuRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    function handleClickOutside(event: MouseEvent) {
      if (menuRef.current && !menuRef.current.contains(event.target as Node)) {
        setOpen(false);
        setMoreOpen(false);
      }
    }
    function handleEscape(event: KeyboardEvent) {
      if (event.key === "Escape") {
        setOpen(false);
        setMoreOpen(false);
      }
    }
    document.addEventListener("mousedown", handleClickOutside);
    document.addEventListener("keydown", handleEscape);
    return () => {
      document.removeEventListener("mousedown", handleClickOutside);
      document.removeEventListener("keydown", handleEscape);
    };
  }, []);

  function closeMenu() {
    setOpen(false);
    setMoreOpen(false);
  }

  function handleAction(action: () => void) {
    closeMenu();
    action();
  }

  return (
    <div className="user-menu" ref={menuRef}>
      <button
        type="button"
        className={`user-chip user-chip--menu ${open ? "is-open" : ""}`}
        onClick={() => {
          setOpen((current) => !current);
          setMoreOpen(false);
        }}
        aria-expanded={open}
        aria-haspopup="menu"
      >
        <span className="user-chip__ring" aria-hidden="true" />
        <span className="user-chip__avatar">{getInitials(user.full_name)}</span>
        <div className="user-chip__info">
          <strong>{user.full_name}</strong>
          <span className={`role-pill role-pill--${user.role}`}>{formatRole(user.role)}</span>
        </div>
        <span className="user-menu__chevron" aria-hidden="true">
          ▾
        </span>
      </button>

      {open && (
        <div className="user-menu__dropdown glass-card" role="menu">
          <div className="user-menu__header">
            <strong>{user.full_name}</strong>
            <span>{user.email}</span>
          </div>

          <button type="button" className="user-menu__item" role="menuitem" onClick={() => handleAction(onProfile)}>
            Profile
          </button>
          <button
            type="button"
            className={`user-menu__item ${currentPage === "dashboard" ? "is-active" : ""}`}
            role="menuitem"
            onClick={() => handleAction(onDashboard)}
          >
            Dashboard
          </button>
          <button
            type="button"
            className={`user-menu__item ${currentPage === "manage-accounts" ? "is-active" : ""}`}
            role="menuitem"
            onClick={() => handleAction(onManageAccounts)}
          >
            Manage Accounts
          </button>

          <div className="user-menu__divider" />

          <div className="user-menu__more">
            <button
              type="button"
              className={`user-menu__item user-menu__item--more ${moreOpen ? "is-open" : ""}`}
              onClick={() => setMoreOpen((current) => !current)}
              aria-expanded={moreOpen}
            >
              More
              <span aria-hidden="true">{moreOpen ? "▴" : "▾"}</span>
            </button>

            {moreOpen && (
              <div className="user-menu__submenu">
                <button
                  type="button"
                  className="user-menu__item user-menu__item--sub"
                  onClick={() => handleAction(onRefresh)}
                >
                  Refresh Data
                </button>
                <button type="button" className="user-menu__item user-menu__item--sub" disabled>
                  Settings
                </button>
                <button type="button" className="user-menu__item user-menu__item--sub" disabled>
                  Help &amp; Support
                </button>
                <button
                  type="button"
                  className="user-menu__item user-menu__item--sub user-menu__item--danger"
                  onClick={() => handleAction(onLogout)}
                >
                  Logout
                </button>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}

interface ProfileModalProps {
  user: UserProfile;
  onClose: () => void;
}

export function ProfileModal({ user, onClose }: ProfileModalProps) {
  function formatRole(role: string) {
    return role.replace("_", " ").replace(/\b\w/g, (char) => char.toUpperCase());
  }

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal glass-card animate-in" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <div>
            <h2>Profile</h2>
            <p className="modal-subtitle">Your manager account details</p>
          </div>
          <button type="button" className="icon-btn ghost" onClick={onClose} aria-label="Close">
            ×
          </button>
        </div>

        <div className="profile-grid">
          <div className="profile-field">
            <span>Full Name</span>
            <strong>{user.full_name}</strong>
          </div>
          <div className="profile-field">
            <span>Employee ID</span>
            <strong>{user.employee_id}</strong>
          </div>
          <div className="profile-field">
            <span>Email</span>
            <strong>{user.email}</strong>
          </div>
          <div className="profile-field">
            <span>Role</span>
            <strong>{formatRole(user.role)}</strong>
          </div>
          <div className="profile-field">
            <span>Department</span>
            <strong>{user.department ?? "—"}</strong>
          </div>
          <div className="profile-field">
            <span>Designation</span>
            <strong>{user.designation ?? "—"}</strong>
          </div>
          <div className="profile-field">
            <span>Last Login</span>
            <strong>{user.last_login ? new Date(user.last_login).toLocaleString() : "—"}</strong>
          </div>
          <div className="profile-field">
            <span>Status</span>
            <strong>{user.is_active ? "Active" : "Inactive"}</strong>
          </div>
        </div>

        <div className="modal-footer">
          <button type="button" className="btn-primary" onClick={onClose}>
            Close
          </button>
        </div>
      </div>
    </div>
  );
}
