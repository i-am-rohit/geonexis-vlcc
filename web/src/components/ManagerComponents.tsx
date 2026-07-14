import type { FormEvent, MouseEvent } from "react";
import { useEffect, useMemo, useState } from "react";
import { api, ApiError } from "../api/client";
import { StateSelect } from "./StateSelect";
import { formatWorkPlace } from "../utils/place";
import type { CreateUserPayload, Executive, UserTrack } from "../types";

interface CreateUserModalProps {
  canCreateManager: boolean;
  onClose: () => void;
  onCreate: (payload: CreateUserPayload) => Promise<void>;
}

const emptyForm: CreateUserPayload = {
  employee_id: "",
  full_name: "",
  email: "",
  password: "",
  role: "executive",
  department: "",
  designation: "",
  phone: "",
  state: "",
  work_location: "",
};

export function CreateUserModal({ canCreateManager, onClose, onCreate }: CreateUserModalProps) {
  const [form, setForm] = useState<CreateUserPayload>(emptyForm);
  const [error, setError] = useState<string | null>(null);
  const [submitting, setSubmitting] = useState(false);

  function updateField<K extends keyof CreateUserPayload>(key: K, value: CreateUserPayload[K]) {
    setForm((current) => ({ ...current, [key]: value }));
  }

  async function handleSubmit(event: FormEvent) {
    event.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await onCreate({
        ...form,
        department: form.department || undefined,
        designation: form.designation || undefined,
        phone: form.phone || undefined,
        state: form.state || undefined,
        work_location: form.work_location || undefined,
      });
      onClose();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not create user");
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal glass-card animate-in" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <div>
            <h2>Create Account</h2>
            <p className="modal-subtitle">Add a new executive or manager to the platform</p>
          </div>
          <button type="button" className="icon-btn ghost" onClick={onClose} aria-label="Close">
            ×
          </button>
        </div>
        <form onSubmit={handleSubmit} className="stack">
          <div className="form-section">
            <h3>Account Details</h3>
            <div className="grid-2">
              <label className="field">
                <span>Employee ID</span>
                <input
                  value={form.employee_id}
                  onChange={(e) => updateField("employee_id", e.target.value)}
                  placeholder="EXE002"
                  required
                />
              </label>
              <label className="field">
                <span>Role</span>
                <select
                  value={form.role}
                  onChange={(e) => updateField("role", e.target.value as "executive" | "manager")}
                >
                  <option value="executive">Executive</option>
                  {canCreateManager && <option value="manager">Manager</option>}
                </select>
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
              <span>Password</span>
              <input
                type="password"
                value={form.password}
                onChange={(e) => updateField("password", e.target.value)}
                placeholder="Min. 8 characters"
                minLength={8}
                required
              />
            </label>
          </div>

          <div className="form-section">
            <h3>Work Information</h3>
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
                <span>State / UT (VLCC Presence)</span>
                <StateSelect
                  value={form.state ?? ""}
                  onChange={(value) => updateField("state", value)}
                />
              </label>
              <label className="field">
                <span>Work Location / Place</span>
                <input
                  value={form.work_location ?? ""}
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
          <div className="modal-footer">
            <button type="button" className="ghost" onClick={onClose}>
              Cancel
            </button>
            <button type="submit" className="btn-primary" disabled={submitting}>
              {submitting ? "Creating..." : "Create Account"}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}

interface ExecutiveTableProps {
  executives: Executive[];
  totalCount: number;
  onCreateClick?: () => void;
  onSelectExecutive?: (executive: Executive) => void;
  onSelectManager?: (manager: Executive) => void;
  hideCreateAction?: boolean;
  emptyLabel?: string;
  showStatusColumn?: boolean;
  showAssignedManagersColumn?: boolean;
}

function getAssignedManagerIds(executive: Executive) {
  if (executive.manager_ids?.length) return executive.manager_ids;
  return executive.manager_id ? [executive.manager_id] : [];
}

export function ExecutiveManagerAssignCell({
  executive,
  managers,
  accessToken,
  onChanged,
  variant = "cell",
}: {
  executive: Executive;
  managers: Executive[];
  accessToken: string | null;
  onChanged?: () => void;
  variant?: "cell" | "panel";
}) {
  const [pendingManagerId, setPendingManagerId] = useState<string | null>(null);
  const [selectedManagerId, setSelectedManagerId] = useState("");
  const [error, setError] = useState<string | null>(null);

  const assignedIds = useMemo(() => new Set(getAssignedManagerIds(executive)), [executive]);
  const assignedManagers = useMemo(
    () => managers.filter((manager) => assignedIds.has(manager.id)),
    [managers, assignedIds],
  );
  const availableManagers = useMemo(
    () => managers.filter((manager) => !assignedIds.has(manager.id)),
    [managers, assignedIds],
  );

  function stopRowClick(event: MouseEvent) {
    event.stopPropagation();
  }

  async function addManager() {
    if (!accessToken || !selectedManagerId) return;
    setPendingManagerId(selectedManagerId);
    setError(null);
    try {
      await api.assignExecutiveToManager(accessToken, selectedManagerId, executive.id);
      setSelectedManagerId("");
      onChanged?.();
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Could not assign manager");
    } finally {
      setPendingManagerId(null);
    }
  }

  async function removeManager(managerId: string) {
    if (!accessToken) return;
    setPendingManagerId(managerId);
    setError(null);
    try {
      await api.unassignExecutiveFromManager(accessToken, managerId, executive.id);
      onChanged?.();
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Could not remove manager");
    } finally {
      setPendingManagerId(null);
    }
  }

  const rowClickHandlers =
    variant === "cell"
      ? { onClick: stopRowClick, onMouseDown: stopRowClick }
      : {};

  return (
    <div
      className={variant === "panel" ? "manager-assign-panel" : "manager-assign-cell"}
      {...rowClickHandlers}
    >
      <div className="manager-chip-list">
        {assignedManagers.length === 0 ? (
          <span className="meta-muted">No managers</span>
        ) : (
          assignedManagers.map((manager) => (
            <span key={manager.id} className="manager-chip">
              <span>{manager.full_name}</span>
              <button
                type="button"
                className="manager-chip__remove"
                disabled={pendingManagerId === manager.id}
                onClick={() => void removeManager(manager.id)}
                aria-label={`Remove ${manager.full_name}`}
              >
                ×
              </button>
            </span>
          ))
        )}
      </div>
      <div className="manager-assign-controls">
        <select
          className="assign-select"
          value={selectedManagerId}
          disabled={availableManagers.length === 0 || pendingManagerId !== null}
          onChange={(event) => setSelectedManagerId(event.target.value)}
        >
          <option value="">Add manager...</option>
          {availableManagers.map((manager) => (
            <option key={manager.id} value={manager.id}>
              {manager.full_name}
            </option>
          ))}
        </select>
        <button
          type="button"
          className="ghost action-btn"
          disabled={!selectedManagerId || pendingManagerId !== null}
          onClick={() => void addManager()}
        >
          {pendingManagerId ? "..." : "Assign"}
        </button>
      </div>
      {error && <span className="manager-assign-error">{error}</span>}
    </div>
  );
}

function formatDateTime(value?: string | null) {
  if (!value) return "—";
  return new Date(value).toLocaleString();
}

function formatActivityLabel(type: string) {
  return type.replace(/_/g, " ").replace(/\b\w/g, (char) => char.toUpperCase());
}

function activityTone(type: string) {
  if (type === "login" || type === "check_in") return "activity-pill--in";
  if (type === "logout" || type === "check_out") return "activity-pill--out";
  if (type === "location") return "activity-pill--travel";
  if (type === "meeting") return "activity-pill--in";
  return "";
}

function routeSourceLabel(source: string) {
  if (source === "check_in") return "Login";
  if (source === "check_out") return "Logout";
  if (source === "track") return "Travel";
  return source;
}

export function UserTrackModal({
  executive,
  accessToken,
  onClose,
  onUpdated,
}: {
  executive: Executive;
  accessToken: string;
  onClose: () => void;
  onUpdated?: () => void;
}) {
  const today = new Date().toISOString().slice(0, 10);
  const [filterDate, setFilterDate] = useState(today);
  const [track, setTrack] = useState<UserTrack | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [closingCheckIn, setClosingCheckIn] = useState(false);
  const [clearingLogin, setClearingLogin] = useState(false);
  const [clearingLogout, setClearingLogout] = useState(false);
  const [currentExecutive, setCurrentExecutive] = useState(executive);
  const isToday = filterDate === today;
  const todayCheckin = track?.checkins[0];

  async function loadTrack(dateValue = filterDate) {
    setLoading(true);
    setError(null);
    try {
      const response = await api.getUserTrack(accessToken, executive.id, dateValue);
      setTrack(response.data);
      setCurrentExecutive(response.data.user);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to load tracking");
    } finally {
      setLoading(false);
    }
  }

  useEffect(() => {
    void loadTrack(filterDate);
  }, [accessToken, executive.id, filterDate]);

  async function handleCloseCheckIn() {
    if (!currentExecutive.is_checked_in) return;
    if (!window.confirm(`Close field check-in for ${currentExecutive.full_name}?`)) return;

    setClosingCheckIn(true);
    setError(null);
    try {
      const response = await api.closeCheckIn(accessToken, currentExecutive.id);
      setCurrentExecutive(response.data);
      await loadTrack(filterDate);
      onUpdated?.();
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to close check-in");
    } finally {
      setClosingCheckIn(false);
    }
  }

  async function handleClearLogin() {
    if (!isToday || !todayCheckin?.checkin_time) return;
    if (
      !window.confirm(
        `Reset today's login for ${currentExecutive.full_name}? They can start work again.`,
      )
    ) {
      return;
    }

    setClearingLogin(true);
    setError(null);
    try {
      const response = await api.clearDailyLogin(accessToken, currentExecutive.id, filterDate);
      setCurrentExecutive(response.data);
      await loadTrack(filterDate);
      onUpdated?.();
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to reset login");
    } finally {
      setClearingLogin(false);
    }
  }

  async function handleClearLogout() {
    if (!isToday || !todayCheckin?.checkout_time) return;
    if (
      !window.confirm(
        `Reset today's logout for ${currentExecutive.full_name}? They will remain checked in.`,
      )
    ) {
      return;
    }

    setClearingLogout(true);
    setError(null);
    try {
      const response = await api.clearDailyLogout(accessToken, currentExecutive.id, filterDate);
      setCurrentExecutive(response.data);
      await loadTrack(filterDate);
      onUpdated?.();
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to reset logout");
    } finally {
      setClearingLogout(false);
    }
  }

  const loginPlace =
    track?.checkins[0]?.checkin_place ??
    track?.activities.find((item) => item.activity_type === "check_in")?.place_name ??
    null;
  const logoutPlace =
    track?.checkins[0]?.checkout_place ??
    track?.activities.find((item) => item.activity_type === "check_out")?.place_name ??
    null;

  return (
    <div className="modal-backdrop" onClick={onClose}>
      <div className="modal modal--wide glass-card animate-in" onClick={(e) => e.stopPropagation()}>
        <div className="modal-header">
          <div>
            <h2>{currentExecutive.full_name}</h2>
            <p className="modal-subtitle">
              {currentExecutive.employee_id} · {formatWorkPlace(currentExecutive.work_location, currentExecutive.state)}
            </p>
          </div>
          <button type="button" className="icon-btn ghost" onClick={onClose} aria-label="Close">
            ×
          </button>
        </div>

        <div className="track-date-filter">
          <label htmlFor="track-date">Activity date</label>
          <input
            id="track-date"
            type="date"
            value={filterDate}
            max={today}
            onChange={(e) => setFilterDate(e.target.value)}
          />
        </div>

        <div className="track-summary">
          <div className="track-stat">
            <span>Login Time</span>
            <div className="track-stat__value-row">
              <strong>{formatDateTime(todayCheckin?.checkin_time)}</strong>
              {isToday && todayCheckin?.checkin_time && (
                <button
                  type="button"
                  className="ghost reset-session-btn"
                  disabled={clearingLogin}
                  onClick={() => void handleClearLogin()}
                >
                  {clearingLogin ? "..." : "Reset login"}
                </button>
              )}
            </div>
          </div>
          <div className="track-stat">
            <span>Login Place</span>
            <strong>{loginPlace ?? "—"}</strong>
          </div>
          <div className="track-stat">
            <span>Logout Time</span>
            <div className="track-stat__value-row">
              <strong>{formatDateTime(todayCheckin?.checkout_time)}</strong>
              {isToday && todayCheckin?.checkout_time && (
                <button
                  type="button"
                  className="ghost reset-session-btn"
                  disabled={clearingLogout}
                  onClick={() => void handleClearLogout()}
                >
                  {clearingLogout ? "..." : "Reset logout"}
                </button>
              )}
            </div>
          </div>
          <div className="track-stat">
            <span>Logout Place</span>
            <strong>{logoutPlace ?? "—"}</strong>
          </div>
        </div>

        <div className="track-summary">
          <div className="track-stat">
            <span>Department</span>
            <strong>{currentExecutive.department ?? "—"}</strong>
          </div>
          <div className="track-stat track-stat--status">
            <span>Field Status</span>
            <div className="track-status-row">
              <strong>{currentExecutive.is_checked_in ? "Checked in" : "Checked out"}</strong>
              {currentExecutive.is_checked_in && (
                <button
                  type="button"
                  className="ghost close-check-btn"
                  disabled={closingCheckIn}
                  onClick={() => void handleCloseCheckIn()}
                >
                  {closingCheckIn ? "Closing..." : "Close check-in"}
                </button>
              )}
            </div>
          </div>
        </div>

        {loading && <p className="track-loading">Loading activity history...</p>}
        {error && (
          <div className="alert alert-error" role="alert">
            {error}
          </div>
        )}

        {!loading && !error && track && (
          <div className="track-panels">
            <section className="track-panel">
              <h3>Activity Timeline</h3>
              {track.activities.length === 0 ? (
                <p className="track-empty">No activity recorded for this date.</p>
              ) : (
                <ul className="activity-timeline">
                  {track.activities.map((item) => (
                    <li key={item.id} className="activity-item">
                      <span className={`activity-pill ${activityTone(item.activity_type)}`}>
                        {formatActivityLabel(item.activity_type)}
                      </span>
                      <div className="activity-item__body">
                        <strong>{formatDateTime(item.occurred_at)}</strong>
                        <span>{item.place_name ?? "No place recorded"}</span>
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </section>

            <section className="track-panel">
              <h3>Field Check-ins</h3>
              {track.checkins.length === 0 ? (
                <p className="track-empty">No field check-in records for this date.</p>
              ) : (
                <ul className="checkin-list">
                  {track.checkins.map((item) => (
                    <li key={item.id} className="checkin-item">
                      <div>
                        <span className="checkin-label">Login time / place</span>
                        <strong>{formatDateTime(item.checkin_time)}</strong>
                        <span className="checkin-place">{item.checkin_place ?? "No place recorded"}</span>
                      </div>
                      <div>
                        <span className="checkin-label">Logout time / place</span>
                        <strong>{formatDateTime(item.checkout_time)}</strong>
                        <span className="checkin-place">{item.checkout_place ?? "—"}</span>
                      </div>
                    </li>
                  ))}
                </ul>
              )}
            </section>

            <section className="track-panel track-panel--route">
              <h3>Half-Hour Places on Route</h3>
              {(track.half_hour_places?.length ?? 0) === 0 ? (
                <p className="track-empty">No half-hour travel places for this date.</p>
              ) : (
                <ol className="route-place-list">
                  {(track.half_hour_places ?? []).map((place, index) => (
                    <li key={place.id} className="route-place-item">
                      <span className="route-place-index">{index + 1}</span>
                      <div className="route-place-body">
                        <strong>{place.place_name ?? "Unknown place"}</strong>
                        <span>
                          {routeSourceLabel(place.source)} · {formatDateTime(place.recorded_at)}
                        </span>
                        <span className="route-place-coords">
                          {place.latitude.toFixed(4)}, {place.longitude.toFixed(4)}
                        </span>
                      </div>
                    </li>
                  ))}
                </ol>
              )}
            </section>
          </div>
        )}

        <div className="modal-footer track-modal-footer">
          {currentExecutive.is_checked_in && (
            <button
              type="button"
              className="ghost close-check-btn"
              disabled={closingCheckIn}
              onClick={() => void handleCloseCheckIn()}
            >
              {closingCheckIn ? "Closing..." : "Close check-in"}
            </button>
          )}
          <button type="button" className="btn-primary" onClick={onClose}>
            Close
          </button>
        </div>
      </div>
    </div>
  );
}

function getInitials(name: string) {
  return name
    .split(" ")
    .map((part) => part[0])
    .join("")
    .slice(0, 2)
    .toUpperCase();
}

export function ExecutiveTable({
  executives,
  totalCount,
  onCreateClick,
  onSelectExecutive,
  onSelectManager,
  hideCreateAction = false,
  emptyLabel = "No executives yet",
  showStatusColumn = true,
  showAssignedManagersColumn = true,
}: ExecutiveTableProps) {
  if (totalCount === 0) {
    return (
      <div className="empty-state">
        <div className="empty-state__icon">👥</div>
        <h3>{emptyLabel}</h3>
        <p>{hideCreateAction ? "No accounts in this list yet." : "Create your first field executive account to get started."}</p>
        {!hideCreateAction && onCreateClick && (
          <button type="button" className="btn-primary" onClick={onCreateClick}>
            + Create Account
          </button>
        )}
      </div>
    );
  }

  if (executives.length === 0) {
    return (
      <div className="empty-state">
        <div className="empty-state__icon">🔍</div>
        <h3>No matches found</h3>
        <p>Try a different search term.</p>
      </div>
    );
  }

  return (
    <>
      <div className="table-wrap">
        <table className="data-table data-table--wide">
          <thead>
            <tr>
              <th>Name</th>
              <th>Contact</th>
              <th>Role</th>
              {showAssignedManagersColumn && <th>Assigned Managers</th>}
              <th>State / UT</th>
              <th>Work Location / Place</th>
              <th>Department</th>
              <th>Login</th>
              <th>Logout</th>
              {showStatusColumn && <th>Status</th>}
            </tr>
          </thead>
          <tbody>
            {executives.map((executive) => {
              const isClickable =
                (executive.role === "executive" && onSelectExecutive) ||
                (executive.role === "manager" && onSelectManager);

              return (
              <tr
                key={executive.id}
                className={isClickable ? "data-table__row--clickable" : undefined}
                onClick={() => {
                  if (executive.role === "executive") onSelectExecutive?.(executive);
                  if (executive.role === "manager") onSelectManager?.(executive);
                }}
              >
                <td>
                  <div className="person-cell">
                    <span className="avatar">{getInitials(executive.full_name)}</span>
                    <div>
                      <strong>{executive.full_name}</strong>
                      <span>{executive.employee_id}</span>
                    </div>
                  </div>
                </td>
                <td>
                  <div className="meta-cell">
                    <span>{executive.email}</span>
                    <span>{executive.phone ?? "No phone"}</span>
                  </div>
                </td>
                <td>
                  <span className={`role-pill role-pill--${executive.role}`}>
                    {executive.role === "manager" ? "Manager" : "Executive"}
                  </span>
                </td>
                {showAssignedManagersColumn && (
                  <td>
                    <div className="meta-cell">
                      <span>
                        {executive.manager_names?.join(", ") ??
                          executive.manager_name ??
                          "Unassigned"}
                      </span>
                    </div>
                  </td>
                )}
                <td>
                  <div className="meta-cell">
                    <span>{executive.state ?? "—"}</span>
                  </div>
                </td>
                <td>
                  <div className="meta-cell">
                    <span>{executive.work_location ?? "—"}</span>
                    <span className="meta-muted">
                      {executive.is_checked_in ? "Currently checked in" : "Not in field"}
                    </span>
                  </div>
                </td>
                <td>
                  <div className="meta-cell">
                    <span>{executive.department ?? "—"}</span>
                    <span>{executive.designation ?? "—"}</span>
                  </div>
                </td>
                <td className="nowrap">{formatDateTime(executive.last_login)}</td>
                <td className="nowrap">{formatDateTime(executive.last_logout)}</td>
                {showStatusColumn && (
                  <td>
                    {executive.role === "executive" ? (
                      <span className={`badge ${executive.is_active ? "active" : "inactive"}`}>
                        {executive.is_active ? "Active" : "Inactive"}
                      </span>
                    ) : (
                      "—"
                    )}
                  </td>
                )}
              </tr>
            );
            })}
          </tbody>
        </table>
      </div>
    </>
  );
}
