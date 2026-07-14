import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { FormEvent, MouseEvent as ReactMouseEvent } from "react";
import { api, ApiError } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import { LoadingSpinner } from "../components/LoadingSpinner";
import { StateSelect } from "../components/StateSelect";

import type { CreateUserPayload, Executive, UpdateUserPayload } from "../types";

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

interface UserAccountModalProps {
  mode: "create" | "edit";
  canCreateManager: boolean;
  account?: Executive;
  onClose: () => void;
  onCreate?: (payload: CreateUserPayload) => Promise<void>;
  onUpdate?: (payload: UpdateUserPayload) => Promise<void>;
}

export function UserAccountModal({
  mode,
  canCreateManager,
  account,
  onClose,
  onCreate,
  onUpdate,
}: UserAccountModalProps) {
  const isEdit = mode === "edit";
  const [form, setForm] = useState({
    employee_id: account?.employee_id ?? "",
    full_name: account?.full_name ?? "",
    email: account?.email ?? "",
    password: "",
    role: (account?.role === "manager" ? "manager" : "executive") as "executive" | "manager",
    department: account?.department ?? "",
    designation: account?.designation ?? "",
    phone: account?.phone ?? "",
    state: account?.state ?? "",
    work_location: account?.work_location ?? "",
    is_active: account?.is_active ?? true,
  });
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);
  const backdropPressed = useRef(false);

  function handleBackdropMouseDown(event: ReactMouseEvent<HTMLDivElement>) {
    backdropPressed.current = event.target === event.currentTarget;
  }

  function handleBackdropClick(event: ReactMouseEvent<HTMLDivElement>) {
    if (event.target === event.currentTarget && backdropPressed.current) {
      onClose();
    }
    backdropPressed.current = false;
  }

  useEffect(() => {
    if (!account) return;
    setForm({
      employee_id: account.employee_id,
      full_name: account.full_name,
      email: account.email,
      password: "",
      role: account.role === "manager" ? "manager" : "executive",
      department: account.department ?? "",
      designation: account.designation ?? "",
      phone: account.phone ?? "",
      state: account.state ?? "",
      work_location: account.work_location ?? "",
      is_active: account.is_active,
    });
  }, [account]);

  function updateField<K extends keyof typeof form>(key: K, value: (typeof form)[K]) {
    setForm((current) => ({ ...current, [key]: value }));
  }

  async function handleSubmit(event: FormEvent) {
    event.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      if (isEdit) {
        const payload: UpdateUserPayload = {
          full_name: form.full_name,
          email: form.email,
          department: form.department || undefined,
          designation: form.designation || undefined,
          phone: form.phone || undefined,
          state: form.state || undefined,
          work_location: form.work_location || undefined,
        };
        if (form.role === "executive") {
          payload.is_active = form.is_active;
        }
        if (form.password) payload.password = form.password;
        await onUpdate?.(payload);
      } else {
        await onCreate?.({
          employee_id: form.employee_id.trim(),
          full_name: form.full_name.trim(),
          email: form.email.trim(),
          password: form.password,
          role: form.role,
          department: form.department.trim() || undefined,
          designation: form.designation.trim() || undefined,
          phone: form.phone.trim() || undefined,
          state: form.state.trim() || undefined,
          work_location: form.work_location.trim() || undefined,
        });
      }
      onClose();
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Could not save account");
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div
      className="modal-backdrop"
      onMouseDown={handleBackdropMouseDown}
      onClick={handleBackdropClick}
    >
      <div
        className="modal modal--account glass-card animate-in"
        onMouseDown={(e) => e.stopPropagation()}
        onClick={(e) => e.stopPropagation()}
      >
        <div className="modal-header modal-header--account">
          <div className="modal-header__icon" aria-hidden="true">
            {isEdit ? "✎" : "+"}
          </div>
          <div>
            <h2>{isEdit ? "Edit Account" : "Create Account"}</h2>
            <p className="modal-subtitle">
              {isEdit
                ? `Updating ${account?.full_name ?? "account"} — changes apply immediately`
                : canCreateManager
                  ? "Choose Executive or Manager and fill in the account details below"
                  : "Create a new field executive account for your team"}
            </p>
          </div>
          <button type="button" className="icon-btn ghost" onClick={onClose} aria-label="Close">
            ×
          </button>
        </div>

        <form onSubmit={handleSubmit} className="account-form stack">
          <div className="form-section form-section--accent">
            <div className="form-section__head">
              <span className="form-section__badge">01</span>
              <h3>Account Details</h3>
            </div>
            <div className="grid-2">
              <label className="field">
                <span>Employee ID</span>
                <input
                  value={form.employee_id}
                  onChange={(e) => updateField("employee_id", e.target.value)}
                  disabled={isEdit}
                  required={!isEdit}
                  minLength={3}
                  placeholder="EXE002"
                />
              </label>
              <label className="field">
                <span>Role</span>
                <select
                  value={form.role}
                  disabled={isEdit}
                  onChange={(e) => {
                    const role = e.target.value as "executive" | "manager";
                    updateField("role", role);
                  }}
                >
                  <option value="executive">Executive</option>
                  {canCreateManager && <option value="manager">Manager</option>}
                </select>
                {!isEdit && form.role === "manager" && (
                  <span className="field-hint">
                    Managers are assigned to the Super Admin Manager by default and use the web portal to monitor assigned executives&apos; field activity, attendance, and routes.
                  </span>
                )}
                {!isEdit && form.role === "executive" && (
                  <span className="field-hint">
                    Executives use the mobile app. Super admin can assign managers from each executive&apos;s profile in the dashboard.
                  </span>
                )}
              </label>
            </div>
            <label className="field">
              <span>Full Name</span>
              <input
                value={form.full_name}
                onChange={(e) => updateField("full_name", e.target.value)}
                placeholder="John Doe"
                required
              />
            </label>
            <div className="grid-2">
              <label className="field">
                <span>Email</span>
                <input
                  type="email"
                  value={form.email}
                  onChange={(e) => updateField("email", e.target.value)}
                  placeholder="john@company.com"
                  required
                />
              </label>
              <label className="field">
                <span>{isEdit ? "New Password" : "Password"}</span>
                <input
                  type="password"
                  value={form.password}
                  onChange={(e) => updateField("password", e.target.value)}
                  placeholder={isEdit ? "Leave blank to keep current" : "Min. 8 characters"}
                  minLength={isEdit ? undefined : 8}
                  required={!isEdit}
                />
              </label>
            </div>
            {isEdit && form.role === "executive" && (
              <label className="field field--inline-status">
                <span>Account Status</span>
                <div className="status-toggle">
                  <button
                    type="button"
                    className={`status-toggle__btn ${form.is_active ? "is-active" : ""}`}
                    onClick={() => updateField("is_active", true)}
                  >
                    Active
                  </button>
                  <button
                    type="button"
                    className={`status-toggle__btn ${!form.is_active ? "is-inactive" : ""}`}
                    onClick={() => updateField("is_active", false)}
                  >
                    Inactive
                  </button>
                </div>
              </label>
            )}
          </div>

          <div className="form-section">
            <div className="form-section__head">
              <span className="form-section__badge">02</span>
              <h3>Work &amp; Location</h3>
            </div>
            <div className="grid-2">
              <label className="field">
                <span>Department</span>
                <input
                  value={form.department}
                  onChange={(e) => updateField("department", e.target.value)}
                  placeholder="Field Operations"
                />
              </label>
              <label className="field">
                <span>Designation</span>
                <input
                  value={form.designation}
                  onChange={(e) => updateField("designation", e.target.value)}
                  placeholder="Executive"
                />
              </label>
            </div>
            <label className="field">
              <span>Phone</span>
              <input
                value={form.phone}
                onChange={(e) => updateField("phone", e.target.value)}
                placeholder="+91 98765 43210"
              />
            </label>
            <div className="grid-2">
              <label className="field">
                <span>State / UT (VLCC)</span>
                <StateSelect value={form.state} onChange={(value) => updateField("state", value)} />
              </label>
              <label className="field">
                <span>Work Location / Place</span>
                <input
                  value={form.work_location}
                  onChange={(e) => updateField("work_location", e.target.value)}
                  placeholder="e.g. South Delhi Territory"
                />
              </label>
            </div>
          </div>

          {error && (
            <div className="alert alert-error" role="alert">
              {error}
            </div>
          )}

          <div className="modal-footer modal-footer--account">
            <button type="button" className="ghost" onClick={onClose}>
              Cancel
            </button>
            <button type="submit" className="btn-primary" disabled={submitting}>
              {submitting ? "Saving..." : isEdit ? "Save Changes" : "Create Account"}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}

function normalizeCreatePayload(payload: CreateUserPayload): CreateUserPayload {
  return {
    employee_id: payload.employee_id.trim(),
    full_name: payload.full_name.trim(),
    email: payload.email.trim().toLowerCase(),
    password: payload.password,
    role: payload.role,
    department: payload.department?.trim() || undefined,
    designation: payload.designation?.trim() || undefined,
    phone: payload.phone?.trim() || undefined,
    state: payload.state?.trim() || undefined,
    work_location: payload.work_location?.trim() || undefined,
    manager_id: payload.manager_id,
  };
}

export function ManageAccountsPage({ onRegisterRefresh }: { onRegisterRefresh?: (refresh: () => void) => void }) {
  const { user, accessToken } = useAuth();
  const [accounts, setAccounts] = useState<Executive[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState<"all" | "active" | "inactive">("all");
  const [roleFilter, setRoleFilter] = useState<"executive" | "manager">("executive");
  const [modalMode, setModalMode] = useState<"create" | "edit" | null>(null);
  const [editingAccount, setEditingAccount] = useState<Executive | null>(null);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);

  const canCreateAccount = user?.role === "super_admin" || user?.role === "manager";
  const canCreateManager = user?.role === "super_admin";

  const loadAccounts = useCallback(async () => {
    if (!accessToken) return;
    setLoading(true);
    setError(null);
    try {
      const response = await api.listExecutives(accessToken);
      setAccounts(response.data ?? []);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to load accounts");
    } finally {
      setLoading(false);
    }
  }, [accessToken]);

  useEffect(() => {
    void loadAccounts();
  }, [loadAccounts]);

  useEffect(() => {
    onRegisterRefresh?.(loadAccounts);
  }, [loadAccounts, onRegisterRefresh]);

  const stats = useMemo(() => {
    const portalAccounts = accounts.filter((account) => account.role !== "super_admin");
    const executiveAccounts = portalAccounts.filter((account) => account.role === "executive");
    const active = executiveAccounts.filter((account) => account.is_active).length;
    const executives = executiveAccounts.length;
    const managers = portalAccounts.filter((account) => account.role === "manager").length;
    return {
      total: portalAccounts.length,
      active,
      inactive: executives - active,
      executives,
      managers,
    };
  }, [accounts]);

  const portalAccounts = useMemo(
    () => accounts.filter((account) => account.role !== "super_admin"),
    [accounts],
  );
  const filteredAccounts = useMemo(() => {
    const query = search.trim().toLowerCase();
    return portalAccounts.filter((account) => {
      if (account.role === "executive") {
        if (statusFilter === "active" && !account.is_active) return false;
        if (statusFilter === "inactive" && account.is_active) return false;
      }
      if (account.role !== roleFilter) return false;
      if (!query) return true;
      return [
        account.full_name,
        account.email,
        account.employee_id,
        account.department,
        account.designation,
        account.state,
        account.work_location,
        account.phone,
      ]
        .filter(Boolean)
        .some((value) => value!.toLowerCase().includes(query));
    });
  }, [portalAccounts, search, statusFilter, roleFilter]);

  async function handleCreate(payload: CreateUserPayload) {
    if (!accessToken) {
      throw new Error("Your session expired. Please sign in again.");
    }
    const normalized = normalizeCreatePayload(payload);
    if (normalized.employee_id.length < 3) {
      throw new Error("Employee ID must be at least 3 characters.");
    }
    if (normalized.password.length < 8) {
      throw new Error("Password must be at least 8 characters.");
    }
    await api.createUser(accessToken, normalized);
    setRoleFilter(normalized.role);
    setSearch("");
    setStatusFilter("all");
    const response = await api.listExecutives(accessToken);
    setAccounts(response.data ?? []);
    setError(null);
    setSuccessMessage(
      `${normalized.full_name} (${normalized.role === "manager" ? "Manager" : "Executive"}) created successfully.`,
    );
  }

  async function handleUpdate(payload: UpdateUserPayload) {
    if (!accessToken) {
      throw new Error("Your session expired. Please sign in again.");
    }
    if (!editingAccount) {
      throw new Error("No account selected to update.");
    }
    await api.updateUser(accessToken, editingAccount.id, payload);
    const response = await api.listExecutives(accessToken);
    setAccounts(response.data ?? []);
    setError(null);
    setSuccessMessage(`${editingAccount.full_name} updated successfully.`);
  }

  async function handleDelete(account: Executive) {
    if (!accessToken) return;
    if (!window.confirm(`Delete ${account.full_name}? This cannot be undone.`)) return;
    setDeletingId(account.id);
    try {
      await api.deleteUser(accessToken, account.id);
      await loadAccounts();
    } finally {
      setDeletingId(null);
    }
  }

  function openCreate() {
    setEditingAccount(null);
    setModalMode("create");
    setSuccessMessage(null);
    setError(null);
  }

  function openEdit(account: Executive) {
    setEditingAccount(account);
    setModalMode("edit");
  }

  function closeModal() {
    setModalMode(null);
    setEditingAccount(null);
  }

  return (
    <div className="manage-page animate-in">
      <header className="manage-hero">
        <div>
          <p className="page-breadcrumb">Dashboard / Manage Accounts</p>
          <h1 className="manage-hero__title">Manage Accounts</h1>
          <p className="manage-hero__subtitle">
            {user?.role === "super_admin"
              ? "Create and manage accounts. Open an executive from the dashboard to assign managers."
              : "Create and manage executive accounts for your field team"}
          </p>
        </div>
        {canCreateAccount && (
          <button type="button" className="btn-primary manage-hero__cta" onClick={openCreate}>
            <span aria-hidden="true">+</span>
            New Account
          </button>
        )}
      </header>

      {successMessage && (
        <div className="alert alert-success manage-success" role="status">
          {successMessage}
        </div>
      )}

      {error && (
        <div className="alert alert-error manage-error" role="alert">
          {error}
        </div>
      )}

      <section className="stats-grid manage-stats">
        <article className="stat-card glass-card">
          <span className="stat-label">Total Accounts</span>
          <strong className="stat-value">{stats.total}</strong>
        </article>
        <article className="stat-card glass-card">
          <span className="stat-label">Executives</span>
          <strong className="stat-value">{stats.executives}</strong>
        </article>
        {user?.role === "super_admin" && (
          <article className="stat-card glass-card">
            <span className="stat-label">Managers</span>
            <strong className="stat-value">{stats.managers}</strong>
          </article>
        )}
        <article className="stat-card glass-card">
          <span className="stat-label">Active Executives</span>
          <strong className="stat-value stat-value--success">{stats.active}</strong>
        </article>
        <article className="stat-card glass-card">
          <span className="stat-label">Inactive Executives</span>
          <strong className="stat-value stat-value--muted">{stats.inactive}</strong>
        </article>
      </section>

      <section className="panel glass-card manage-panel">
        {user?.role === "super_admin" ? (
          <div className="manage-role-tabs" role="tablist" aria-label="Account type">
            <button
              type="button"
              role="tab"
              aria-selected={roleFilter === "executive"}
              className={`manage-role-tab ${roleFilter === "executive" ? "is-active" : ""}`}
              onClick={() => {
                setRoleFilter("executive");
                setStatusFilter("all");
              }}
            >
              <span>Executives</span>
              <strong>{stats.executives}</strong>
            </button>
            <button
              type="button"
              role="tab"
              aria-selected={roleFilter === "manager"}
              className={`manage-role-tab ${roleFilter === "manager" ? "is-active" : ""}`}
              onClick={() => {
                setRoleFilter("manager");
                setStatusFilter("all");
              }}
            >
              <span>Managers</span>
              <strong>{stats.managers}</strong>
            </button>
          </div>
        ) : (
          <div className="manage-role-tabs manage-role-tabs--single">
            <div className="manage-role-tab is-active" aria-current="page">
              <span>Executives</span>
              <strong>{stats.executives}</strong>
            </div>
          </div>
        )}

        <div className="manage-toolbar">
          <div className="search-field">
            <span className="search-field__icon" aria-hidden="true">
              <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
                <circle cx="11" cy="11" r="7" />
                <path d="M20 20l-3.5-3.5" />
              </svg>
            </span>
            <input
              className="search-field__input"
              type="search"
              placeholder="Search by name, email, ID, state..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
            />
          </div>

          {roleFilter === "executive" && (
            <div className="manage-filters">
              {(["all", "active", "inactive"] as const).map((filter) => (
                <button
                  key={filter}
                  type="button"
                  className={`filter-chip ${statusFilter === filter ? "is-active" : ""}`}
                  onClick={() => setStatusFilter(filter)}
                >
                  {filter === "all" ? "All" : filter === "active" ? "Active" : "Inactive"}
                </button>
              ))}
            </div>
          )}

          <button type="button" className="ghost manage-refresh" onClick={() => void loadAccounts()}>
            Refresh
          </button>
        </div>

        {loading && <LoadingSpinner label="Loading accounts..." />}
        {error && (
          <div className="alert alert-error" role="alert">
            {error}
          </div>
        )}

        {!loading && !error && filteredAccounts.length === 0 && (
          <div className="empty-state manage-empty">
            <div className="empty-state__icon">👤</div>
            <h3>{portalAccounts.length === 0 ? "No accounts yet" : "No matches found"}</h3>
            <p>
              {portalAccounts.length === 0
                ? user?.role === "super_admin"
                  ? "Create your first executive or manager account to get started."
                  : "Create your first executive account to start managing field operations."
                : "Try adjusting your search or filter criteria."}
            </p>
            {portalAccounts.length === 0 && canCreateAccount && (
              <button type="button" className="btn-primary" onClick={openCreate}>
                + Create Account
              </button>
            )}
          </div>
        )}

        {!loading && !error && filteredAccounts.length > 0 && (
          <div className="table-wrap manage-table-wrap">
            <table className="data-table manage-table">
              <thead>
                <tr>
                  <th>Account</th>
                  <th>Contact</th>
                  <th>Role</th>
                  <th>Department</th>
                  <th>State / UT</th>
                  <th>Work Location</th>
                  {roleFilter === "executive" && <th>Status</th>}
                  <th />
                </tr>
              </thead>
              <tbody>
                {filteredAccounts.map((account) => (
                  <tr key={account.id}>
                    <td>
                      <div className="person-cell">
                        <span className="avatar">{getInitials(account.full_name)}</span>
                        <div>
                          <strong>{account.full_name}</strong>
                          <span>{account.employee_id}</span>
                        </div>
                      </div>
                    </td>
                    <td>
                      <div className="meta-cell">
                        <span>{account.email}</span>
                        <span>{account.phone ?? "No phone"}</span>
                      </div>
                    </td>
                    <td>
                      <span className={`role-pill role-pill--${account.role}`}>{formatRole(account.role)}</span>
                    </td>
                    <td>
                      <div className="meta-cell">
                        <span>{account.department ?? "—"}</span>
                        <span>{account.designation ?? "—"}</span>
                      </div>
                    </td>
                    <td>
                      {account.state ? (
                        <span className="location-tag">{account.state}</span>
                      ) : (
                        "—"
                      )}
                    </td>
                    <td>
                      <span className="place-text">{account.work_location ?? "—"}</span>
                    </td>
                    {roleFilter === "executive" && (
                      <td>
                        <span className={`badge ${account.is_active ? "active" : "inactive"}`}>
                          {account.is_active ? "Active" : "Inactive"}
                        </span>
                      </td>
                    )}
                    <td className="actions-cell">
                      <div className="row-actions">
                        {user?.role === "super_admin" ? (
                          <>
                            <button type="button" className="ghost action-btn" onClick={() => openEdit(account)}>
                              Edit
                            </button>
                            <button
                              type="button"
                              className="danger-btn"
                              disabled={deletingId === account.id}
                              onClick={() => void handleDelete(account)}
                            >
                              {deletingId === account.id ? "..." : "Delete"}
                            </button>
                          </>
                        ) : (
                          <span className="meta-muted">No actions</span>
                        )}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
            <p className="manage-table-footer">
              Showing {filteredAccounts.length} of {portalAccounts.length} accounts
            </p>
          </div>
        )}
      </section>

      {modalMode === "create" && canCreateAccount && (
        <UserAccountModal
          mode="create"
          canCreateManager={canCreateManager}
          onClose={closeModal}
          onCreate={handleCreate}
        />
      )}

      {modalMode === "edit" && editingAccount && user?.role === "super_admin" && (
        <UserAccountModal
          mode="edit"
          canCreateManager={user?.role === "super_admin"}
          account={editingAccount}
          onClose={closeModal}
          onUpdate={handleUpdate}
        />
      )}
    </div>
  );
}
