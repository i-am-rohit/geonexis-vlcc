import { useEffect, useRef, useState, type ChangeEvent } from "react";
import type { UserProfile } from "../types";
import { api, ApiError } from "../api/client";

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

function profilePhotoSrc(url?: string | null) {
  if (!url) return null;
  if (url.startsWith("http://") || url.startsWith("https://")) return url;
  const apiBase = import.meta.env.VITE_API_BASE_URL ?? "";
  return `${apiBase}${url}`;
}

function ProfileAvatar({
  user,
  size = "md",
}: {
  user: UserProfile;
  size?: "sm" | "md" | "lg";
}) {
  const photoSrc = profilePhotoSrc(user.profile_photo_url);
  const className =
    size === "lg" ? "profile-avatar profile-avatar--lg" : size === "sm" ? "user-chip__avatar" : "profile-avatar";

  if (photoSrc) {
    return <img className={`${className} profile-avatar--image`} src={photoSrc} alt={user.full_name} />;
  }

  return <span className={className}>{getInitials(user.full_name)}</span>;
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
        <ProfileAvatar user={user} size="sm" />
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
  accessToken: string;
  onClose: () => void;
  onPhotoUpdated: () => void;
}

export function ProfileModal({ user, accessToken, onClose, onPhotoUpdated }: ProfileModalProps) {
  const fileInputRef = useRef<HTMLInputElement>(null);
  const [profile, setProfile] = useState(user);
  const [uploading, setUploading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [photoVersion, setPhotoVersion] = useState(0);

  useEffect(() => {
    setProfile(user);
  }, [user]);

  function formatRole(role: string) {
    return role.replace("_", " ").replace(/\b\w/g, (char) => char.toUpperCase());
  }

  async function handlePhotoChange(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0];
    event.target.value = "";
    if (!file) return;

    setUploading(true);
    setError(null);
    try {
      const updated = await api.uploadProfilePhoto(accessToken, file);
      setProfile(updated);
      onPhotoUpdated();
      setPhotoVersion((current) => current + 1);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Could not upload photo");
    } finally {
      setUploading(false);
    }
  }

  const photoSrc = profilePhotoSrc(profile.profile_photo_url);
  const displayPhotoSrc = photoSrc ? `${photoSrc}${photoSrc.includes("?") ? "&" : "?"}v=${photoVersion}` : null;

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

        <div className="profile-photo-section">
          <div className="profile-photo-section__avatar-wrap">
            {displayPhotoSrc ? (
              <img
                className="profile-avatar profile-avatar--lg profile-avatar--image"
                src={displayPhotoSrc}
                alt={profile.full_name}
              />
            ) : (
              <span className="profile-avatar profile-avatar--lg">{getInitials(profile.full_name)}</span>
            )}
          </div>
          <div className="profile-photo-section__actions">
            <input
              ref={fileInputRef}
              type="file"
              accept="image/jpeg,image/png,image/webp"
              hidden
              onChange={(event) => void handlePhotoChange(event)}
            />
            <button
              type="button"
              className="btn-primary"
              disabled={uploading}
              onClick={() => fileInputRef.current?.click()}
            >
              {uploading ? "Uploading..." : profile.profile_photo_url ? "Change Photo" : "Add Photo"}
            </button>
            <p className="profile-photo-section__hint">JPG, PNG, or WebP. Used in your profile and menu avatar.</p>
            {error && (
              <div className="alert alert-error" role="alert">
                {error}
              </div>
            )}
          </div>
        </div>

        <div className="profile-grid">
          <div className="profile-field">
            <span>Full Name</span>
            <strong>{profile.full_name}</strong>
          </div>
          <div className="profile-field">
            <span>Employee ID</span>
            <strong>{profile.employee_id}</strong>
          </div>
          <div className="profile-field">
            <span>Email</span>
            <strong>{profile.email}</strong>
          </div>
          <div className="profile-field">
            <span>Role</span>
            <strong>{formatRole(profile.role)}</strong>
          </div>
          <div className="profile-field">
            <span>Department</span>
            <strong>{profile.department ?? "—"}</strong>
          </div>
          <div className="profile-field">
            <span>Designation</span>
            <strong>{profile.designation ?? "—"}</strong>
          </div>
          <div className="profile-field">
            <span>Last Login</span>
            <strong>{profile.last_login ? new Date(profile.last_login).toLocaleString() : "—"}</strong>
          </div>
          {profile.role === "executive" && (
            <div className="profile-field">
              <span>Status</span>
              <strong>{profile.is_active ? "Active" : "Inactive"}</strong>
            </div>
          )}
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
