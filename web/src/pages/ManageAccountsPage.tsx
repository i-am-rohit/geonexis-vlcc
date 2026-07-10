import type { FormEvent } from "react";
import { useCallback, useEffect, useMemo, useState } from "react";
import { api, ApiError } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import { LoadingSpinner } from "../components/LoadingSpinner";
import { StateSelect } from "../components/StateSelect";
import { ExecutiveTrackPage } from "./ExecutiveTrackPage";
import { ManagerTeamPage } from "./ManagerTeamPage";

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
  managers: Executive[];
  account?: Executive;
  onClose: () => void;
  onCreate?: (payload: CreateUserPayload) => Promise<void>;
  onUpdate?: (payload: UpdateUserPayload) => Promise<void>;
}

export function UserAccountModal({
  mode,
  canCreateManager,
  managers,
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
    manager_id: account?.manager_id ?? "",
    department: account?.department ?? "",
    designation: account?.designation ?? "",
    phone: account?.phone ?? "",
    state: account?.state ?? "",
    work_location: account?.work_location ?? "",
    is_active: account?.is_active ?? true,
  });
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    if (!account) return;
    setForm({
      employee_id: account.employee_id,
      full_name: account.full_name,
      email: account.email,
      password: "",
      role: account.role === "manager" ? "manager" : "executive",
      manager_id: account.manager_id ?? "",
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
          is_active: form.is_active,
        };
        if (account?.role === "executive" && canCreateManager) {
          payload.manager_id = form.manager_id || null;
        }
        if (form.password) payload.password = form.password;
        await onUpdate?.(payload);
      } else {
        await onCreate?.({
          employee_id: form.employee_id,
          full_name: form.full_name,
          email: form.email,
          password: form.password,
          role: form.role,
          manager_id: form.role === "executive" && form.manager_id ? form.manager_id : undefined,
          department: form.department || undefined,
          designation: form.designation || undefined,
          phone: form.phone || undefined,
          state: form.state || undefined,
          work_location: form.work_location || undefined,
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
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal modal--account glass-card animate-in" onClick={(e) => e.stopPropagation()}>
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
                    if (role === "manager") {
                      updateField("manager_id", "");
                    }
                  }}
                >
                  <option value="executive">Executive</option>
                  {canCreateManager && <option value="manager">Manager</option>}
                </select>
                {!isEdit && form.role === "manager" && (
                  <span className="field-hint">
                    Managers use the web portal to monitor assigned executives&apos; field activity, attendance, and routes.
                  </span>
                )}
                {!isEdit && form.role === "executive" && (
                  <span className="field-hint">
                    {canCreateManager
                      ? "Executives use the mobile app. Assign a manager below to show their activity on the manager dashboard."
                      : "Managers can create executive accounts only."}
                  </span>
                )}
              </label>
            </div>
            {canCreateManager && form.role === "executive" && (
              <label className="field">
                <span>Reporting Manager</span>
                <select
                  value={form.manager_id}
                  onChange={(e) => updateField("manager_id", e.target.value)}
                >
                  <option value="">Unassigned</option>
                  {managers.map((manager) => (
                    <option key={manager.id} value={manager.id}>
                      {manager.full_name} ({manager.employee_id})
                    </option>
                  ))}
                </select>
              </label>
            )}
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
            {isEdit && (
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

export function ManageAccountsPage({ onRegisterRefresh }: { onRegisterRefresh?: (refresh: () => void) => void }) {
  const { user, accessToken } = useAuth();
  const [accounts, setAccounts] = useState<Executive[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState<"all" | "active" | "inactive">("all");
  const [roleFilter, setRoleFilter] = useState<"all" | "executive" | "manager">("all");
  const [modalMode, setModalMode] = useState<"create" | "edit" | null>(null);
  const [editingAccount, setEditingAccount] = useState<Executive | null>(null);
  const [teamManager, setTeamManager] = useState<Executive | null>(null);
  const [teamTrackExecutive, setTeamTrackExecutive] = useState<Executive | null>(null);
  const [teamTrackDate, setTeamTrackDate] = useState<string | undefined>();
  const [deletingId, setDeletingId] = useState<string | null>(null);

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
    const active = accounts.filter((a) => a.is_active).length;
    const executives = accounts.filter((a) => a.role === "executive").length;
    const managers = accounts.filter((a) => a.role === "manager").length;
    return { total: accounts.length, active, inactive: accounts.length - active, executives, managers };
  }, [accounts]);

  const managerOptions = useMemo(
    () => accounts.filter((account) => account.role === "manager"),
    [accounts],
  );

  const filteredAccounts = useMemo(() => {
    const query = search.trim().toLowerCase();
    return accounts.filter((account) => {
      if (statusFilter === "active" && !account.is_active) return false;
      if (statusFilter === "inactive" && account.is_active) return false;
      if (roleFilter === "executive" && account.role !== "executive") return false;
      if (roleFilter === "manager" && account.role !== "manager") return false;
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
  }, [accounts, search, statusFilter, roleFilter]);

  async function handleCreate(payload: CreateUserPayload) {
    if (!accessToken) return;
    await api.createUser(accessToken, payload);
    await loadAccounts();
  }

  async function handleUpdate(payload: UpdateUserPayload) {
    if (!accessToken || !editingAccount) return;
    await api.updateUser(accessToken, editingAccount.id, payload);
    await loadAccounts();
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
  }

  function openEdit(account: Executive) {
    setEditingAccount(account);
    setModalMode("edit");
  }

  function closeModal() {
    setModalMode(null);
    setEditingAccount(null);
  }

  if (teamTrackExecutive && accessToken) {
    return (
      <ExecutiveTrackPage
        executive={teamTrackExecutive}
        selectedDate={teamTrackDate}
        onBack={() => {
          setTeamTrackExecutive(null);
          setTeamTrackDate(undefined);
        }}
        onSelectDate={setTeamTrackDate}
        onClearDate={() => setTeamTrackDate(undefined)}
        onDelete={async (executive) => {
          await handleDelete(executive);
          setTeamTrackExecutive(null);
          setTeamTrackDate(undefined);
        }}
      />
    );
  }

  if (teamManager) {
    return (
      <ManagerTeamPage
        manager={teamManager}
        executives={accounts}
        onBack={() => setTeamManager(null)}
        onSelectExecutive={setTeamTrackExecutive}
      />
    );
  }

  return (
    <div className="manage-page animate-in">
      <header className="manage-hero">
        <div>
          <p className="page-breadcrumb">Dashboard / Manage Accounts</p>
          <h1 className="manage-hero__title">Manage Accounts</h1>
          <p className="manage-hero__subtitle">
            {user?.role === "super_admin"
              ? "Create and manage executive and manager accounts across VLCC states"
              : "Create and manage executive accounts for your field team"}
          </p>
        </div>
        <button type="button" className="btn-primary manage-hero__cta" onClick={openCreate}>
          <span aria-hidden="true">+</span>
          New Account
        </button>
      </header>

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
          <span className="stat-label">Active</span>
          <strong className="stat-value stat-value--success">{stats.active}</strong>
        </article>
      </section>

      <section className="panel glass-card manage-panel">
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

          <div className="manage-filters">
            {(["all", "executive", "manager"] as const).map((filter) => {
              if (filter === "manager" && user?.role !== "super_admin") return null;
              return (
                <button
                  key={filter}
                  type="button"
                  className={`filter-chip ${roleFilter === filter ? "is-active" : ""}`}
                  onClick={() => setRoleFilter(filter)}
                >
                  {filter === "all" ? "All roles" : filter === "executive" ? "Executives" : "Managers"}
                </button>
              );
            })}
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

          <button type="button" className="ghost manage-refresh" onClick={() => void loadAccounts()}>
            Refresh
          </button>
        </div>

        {roleFilter === "manager" && user?.role === "super_admin" && (
          <p className="panel-subtitle manage-role-hint">
            Manager accounts monitor executive field activity. Use <strong>Team activity</strong> on a manager row to view their assigned executives.
          </p>
        )}

        {loading && <LoadingSpinner label="Loading accounts..." />}
        {error && (
          <div className="alert alert-error" role="alert">
            {error}
          </div>
        )}

        {!loading && !error && filteredAccounts.length === 0 && (
          <div className="empty-state manage-empty">
            <div className="empty-state__icon">👤</div>
            <h3>{accounts.length === 0 ? "No accounts yet" : "No matches found"}</h3>
            <p>
              {accounts.length === 0
                ? user?.role === "super_admin"
                  ? "Create your first executive or manager account to get started."
                  : "Create your first executive account to start managing field operations."
                : "Try adjusting your search or filter criteria."}
            </p>
            {accounts.length === 0 && (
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
                  <th>Status</th>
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
                    <td>
                      <span className={`badge ${account.is_active ? "active" : "inactive"}`}>
                        {account.is_active ? "Active" : "Inactive"}
                      </span>
                    </td>
                    <td className="actions-cell">
                      <div className="row-actions">
                        {account.role === "manager" && user?.role === "super_admin" && (
                          <button type="button" className="ghost action-btn" onClick={() => setTeamManager(account)}>
                            Team activity
                          </button>
                        )}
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
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
            <p className="manage-table-footer">
              Showing {filteredAccounts.length} of {accounts.length} accounts
            </p>
          </div>
        )}
      </section>

      {modalMode === "create" && (
        <UserAccountModal
          mode="create"
          canCreateManager={user?.role === "super_admin"}
          managers={managerOptions}
          onClose={closeModal}
          onCreate={handleCreate}
        />
      )}

      {modalMode === "edit" && editingAccount && (
        <UserAccountModal
          mode="edit"
          canCreateManager={user?.role === "super_admin"}
          managers={managerOptions}
          account={editingAccount}
          onClose={closeModal}
          onUpdate={handleUpdate}
        />
      )}
    </div>
  );
}
