import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { api, ApiError } from "../api/client";
import { useAuth } from "../auth/AuthContext";
import { UserTrackDetails } from "../components/UserTrackDetails";
import { ExecutiveManagerAssignCell } from "../components/ManagerComponents";
import { formatWorkPlace } from "../utils/place";
import type { ActivityDaySummary, Executive } from "../types";

interface ExecutiveTrackPageProps {
  executive: Executive;
  selectedDate?: string;
  onBack: () => void;
  onSelectDate: (date: string) => void;
  onClearDate: () => void;
  onDelete: (executive: Executive) => Promise<void>;
  onExecutiveUpdated?: (executive: Executive) => void;
  managers?: Executive[];
  canAssignManagers?: boolean;
  canDeleteAccount?: boolean;
  onAssignmentChange?: () => void;
}

type RangePreset = "current-month" | "previous-month" | "custom";
type DayLimit = 10 | 15 | 20 | 30;

const DAY_LIMIT_OPTIONS: DayLimit[] = [10, 15, 20, 30];

function formatYmd(value: Date) {
  const year = value.getFullYear();
  const month = String(value.getMonth() + 1).padStart(2, "0");
  const day = String(value.getDate()).padStart(2, "0");
  return `${year}-${month}-${day}`;
}

function formatDateLabel(value: string) {
  return new Date(`${value}T12:00:00`).toLocaleDateString(undefined, {
    weekday: "short",
    month: "short",
    day: "numeric",
    year: "numeric",
  });
}

function formatTime(value?: string | null) {
  if (!value) return "—";
  return new Date(value).toLocaleTimeString(undefined, {
    hour: "2-digit",
    minute: "2-digit",
  });
}

function dayStatus(day: ActivityDaySummary) {
  if (day.has_check_in && day.has_check_out) return "completed";
  if (day.has_check_in) return "checked-in";
  if (day.activity_count > 0) return "activity";
  return "empty";
}

function resolveRange(
  preset: RangePreset,
  customFrom: string,
  customTo: string,
): { fromDate?: string; toDate?: string } | null {
  const today = new Date();

  if (preset === "current-month") {
    const start = new Date(today.getFullYear(), today.getMonth(), 1);
    return { fromDate: formatYmd(start), toDate: formatYmd(today) };
  }

  if (preset === "previous-month") {
    const start = new Date(today.getFullYear(), today.getMonth() - 1, 1);
    const end = new Date(today.getFullYear(), today.getMonth(), 0);
    return { fromDate: formatYmd(start), toDate: formatYmd(end) };
  }

  if (!customFrom || !customTo) return null;
  const from = customFrom <= customTo ? customFrom : customTo;
  const to = customFrom <= customTo ? customTo : customFrom;
  return { fromDate: from, toDate: to };
}

export function ExecutiveTrackPage({
  executive,
  selectedDate,
  onBack,
  onSelectDate,
  onClearDate,
  onDelete,
  onExecutiveUpdated,
  managers = [],
  canAssignManagers = false,
  canDeleteAccount = false,
  onAssignmentChange,
}: ExecutiveTrackPageProps) {
  const { accessToken } = useAuth();
  const [allDays, setAllDays] = useState<ActivityDaySummary[]>([]);
  const [currentExecutive, setCurrentExecutive] = useState(executive);
  const [rangeLabel, setRangeLabel] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [deleting, setDeleting] = useState(false);
  const [closingCheckIn, setClosingCheckIn] = useState(false);
  const [rangePreset, setRangePreset] = useState<RangePreset>("current-month");
  const [dayLimit, setDayLimit] = useState<DayLimit>(15);
  const [customFrom, setCustomFrom] = useState(() => {
    const today = new Date();
    const start = new Date(today.getFullYear(), today.getMonth(), 1);
    return formatYmd(start);
  });
  const [customTo, setCustomTo] = useState(() => formatYmd(new Date()));
  const onExecutiveUpdatedRef = useRef(onExecutiveUpdated);

  useEffect(() => {
    onExecutiveUpdatedRef.current = onExecutiveUpdated;
  }, [onExecutiveUpdated]);

  useEffect(() => {
    setCurrentExecutive(executive);
    setAllDays([]);
    setRangeLabel("");
    setError(null);
    setLoading(true);
    setRangePreset("current-month");
    setDayLimit(15);
    const today = new Date();
    const start = new Date(today.getFullYear(), today.getMonth(), 1);
    setCustomFrom(formatYmd(start));
    setCustomTo(formatYmd(today));
  }, [executive.id]);

  const visibleDays = useMemo(() => {
    if (allDays.length <= dayLimit) return allDays;
    return allDays.slice(-dayLimit);
  }, [allDays, dayLimit]);

  const loadSummary = useCallback(async (options?: { silent?: boolean }) => {
    if (!accessToken) return;

    const range = resolveRange(rangePreset, customFrom, customTo);
    if (!range) {
      setError("Select both start and end dates for a custom range.");
      setLoading(false);
      return;
    }

    if (!options?.silent) {
      setLoading(true);
    }
    setError(null);
    try {
      const response = await api.getUserActivitySummary(accessToken, executive.id, range);
      setAllDays(response.data.days ?? []);
      setCurrentExecutive(response.data.user);
      setRangeLabel(
        `${formatDateLabel(response.data.from_date)} – ${formatDateLabel(response.data.to_date)}`,
      );
      onExecutiveUpdatedRef.current?.(response.data.user);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to load activity dates");
    } finally {
      setLoading(false);
    }
  }, [accessToken, executive.id, rangePreset, customFrom, customTo]);

  useEffect(() => {
    if (selectedDate) return;
    if (rangePreset === "custom") return;
    void loadSummary();
  }, [executive.id, selectedDate, loadSummary, rangePreset]);

  async function handleCloseCheckIn() {
    if (!accessToken || !currentExecutive.is_checked_in) return;
    if (!window.confirm(`Close field check-in for ${currentExecutive.full_name}?`)) return;

    setClosingCheckIn(true);
    setError(null);
    try {
      const response = await api.closeCheckIn(accessToken, currentExecutive.id);
      setCurrentExecutive(response.data);
      onExecutiveUpdatedRef.current?.(response.data);
      if (!selectedDate) {
        await loadSummary({ silent: true });
      }
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to close check-in");
    } finally {
      setClosingCheckIn(false);
    }
  }

  async function handleDelete() {
    if (!window.confirm(`Delete ${currentExecutive.full_name}? This cannot be undone.`)) return;
    setDeleting(true);
    setError(null);
    try {
      await onDelete(currentExecutive);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to delete account");
      setDeleting(false);
    }
  }

  const refreshExecutiveManagers = useCallback(async () => {
    if (!accessToken) return;
    try {
      const response = await api.listExecutives(accessToken);
      const updated = (response.data ?? []).find((user) => user.id === currentExecutive.id);
      if (updated) {
        setCurrentExecutive(updated);
        onExecutiveUpdatedRef.current?.(updated);
      }
      onAssignmentChange?.();
    } catch {
      // Assignment succeeded; directory refresh is best-effort.
      onAssignmentChange?.();
    }
  }, [accessToken, currentExecutive.id, onAssignmentChange]);

  const pageActions = !selectedDate ? (
    <div className="track-page__actions">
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
      {canDeleteAccount && (
        <button
          type="button"
          className="danger-btn"
          disabled={deleting}
          onClick={() => void handleDelete()}
        >
          {deleting ? "Deleting..." : "Delete account"}
        </button>
      )}
    </div>
  ) : null;

  if (selectedDate) {
    return (
      <div className="track-page">
        <header className="track-page__header">
          <button type="button" className="ghost track-page__back" onClick={onClearDate}>
            ← Back to dates
          </button>
          <div>
            <p className="page-breadcrumb">Dashboard / {currentExecutive.full_name} / {selectedDate}</p>
            <h1 className="track-page__title">{formatDateLabel(selectedDate)}</h1>
            <p className="track-page__subtitle">
              {currentExecutive.employee_id} · {formatWorkPlace(currentExecutive.work_location, currentExecutive.state)}
            </p>
          </div>
        </header>

        <UserTrackDetails
          executive={currentExecutive}
          accessToken={accessToken!}
          filterDate={selectedDate}
          onExecutiveUpdated={(user) => {
            setCurrentExecutive(user);
            onExecutiveUpdatedRef.current?.(user);
          }}
        />
      </div>
    );
  }

  return (
    <div className="track-page">
      <header className="track-page__header">
        <button type="button" className="ghost track-page__back" onClick={onBack}>
          ← Back to directory
        </button>
        <div className="track-page__header-main">
          <div className="track-page__hero">
            <div className="track-page__avatar">{currentExecutive.full_name.slice(0, 2).toUpperCase()}</div>
            <div>
              <p className="page-breadcrumb">Dashboard / Executive profile</p>
              <h1 className="track-page__title">{currentExecutive.full_name}</h1>
              <p className="track-page__subtitle">
                {currentExecutive.employee_id} · {formatWorkPlace(currentExecutive.work_location, currentExecutive.state)}
              </p>
              <p className="track-page__hint">Filter dates below, then select any day to view full track details.</p>
            </div>
          </div>
          {pageActions}
        </div>
      </header>

      {error && (
        <div className="alert alert-error" role="alert">
          {error}
        </div>
      )}

      {canAssignManagers && !selectedDate && (
        <section className="panel glass-card executive-managers-panel">
          <div className="executive-managers-panel__head">
            <div>
              <h2>Assigned managers</h2>
              <p className="panel-subtitle">
                Assign one or more managers to supervise this executive&apos;s field activity.
              </p>
            </div>
          </div>
          <ExecutiveManagerAssignCell
            executive={currentExecutive}
            managers={managers}
            accessToken={accessToken}
            onChanged={() => void refreshExecutiveManagers()}
            variant="panel"
          />
        </section>
      )}

      <section className="panel glass-card track-calendar-panel">
        <div className="track-calendar-panel__head">
          <div>
            <h2>Activity dates</h2>
            <p className="panel-subtitle">
              {rangeLabel || "Loading date range..."}
              {allDays.length > dayLimit && (
                <> · Showing last {dayLimit} of {allDays.length} days</>
              )}
            </p>
          </div>
          <div className="track-calendar-legend">
            <span><i className="legend-dot legend-dot--completed" /> Work completed</span>
            <span><i className="legend-dot legend-dot--checked-in" /> Checked in</span>
            <span><i className="legend-dot legend-dot--activity" /> Activity only</span>
          </div>
        </div>

        <div className="track-filters">
          <div className="track-filters__group">
            <span className="track-filters__label">Date range</span>
            <div className="track-filters__chips">
              {([
                ["current-month", "Current month"],
                ["previous-month", "Previous month"],
                ["custom", "Custom range"],
              ] as const).map(([value, label]) => (
                <button
                  key={value}
                  type="button"
                  className={`filter-chip ${rangePreset === value ? "is-active" : ""}`}
                  onClick={() => setRangePreset(value)}
                >
                  {label}
                </button>
              ))}
            </div>
          </div>

          {rangePreset === "custom" && (
            <div className="track-filters__custom">
              <label className="track-filters__date-field">
                <span>From</span>
                <input
                  type="date"
                  value={customFrom}
                  max={customTo || undefined}
                  onChange={(e) => setCustomFrom(e.target.value)}
                />
              </label>
              <label className="track-filters__date-field">
                <span>To</span>
                <input
                  type="date"
                  value={customTo}
                  min={customFrom || undefined}
                  max={formatYmd(new Date())}
                  onChange={(e) => setCustomTo(e.target.value)}
                />
              </label>
              <button
                type="button"
                className="btn-primary track-filters__apply"
                onClick={() => void loadSummary()}
              >
                Apply range
              </button>
            </div>
          )}

          <div className="track-filters__group">
            <span className="track-filters__label">Show days</span>
            <div className="track-filters__chips">
              {DAY_LIMIT_OPTIONS.map((limit) => (
                <button
                  key={limit}
                  type="button"
                  className={`filter-chip ${dayLimit === limit ? "is-active" : ""}`}
                  onClick={() => setDayLimit(limit)}
                >
                  {limit} days
                </button>
              ))}
            </div>
          </div>
        </div>

        {loading && visibleDays.length === 0 ? (
          <div className="track-date-grid track-date-grid--loading" aria-hidden="true">
            {Array.from({ length: 12 }).map((_, index) => (
              <div key={index} className="track-date-card track-date-card--skeleton" />
            ))}
          </div>
        ) : visibleDays.length === 0 ? (
          <div className="empty-state track-empty">
            <div className="empty-state__icon">📅</div>
            <h3>No dates in this range</h3>
            <p>Try a different month or custom date range.</p>
          </div>
        ) : (
          <div className="track-date-grid">
            {visibleDays.map((day) => {
              const status = dayStatus(day);
              const isToday = day.date === new Date().toISOString().slice(0, 10);
              return (
                <button
                  key={day.date}
                  type="button"
                  className={`track-date-card track-date-card--${status} ${isToday ? "is-today" : ""}`}
                  onClick={() => onSelectDate(day.date)}
                >
                  <span className="track-date-card__weekday">
                    {new Date(`${day.date}T12:00:00`).toLocaleDateString(undefined, { weekday: "short" })}
                  </span>
                  <strong className="track-date-card__day">
                    {new Date(`${day.date}T12:00:00`).toLocaleDateString(undefined, { day: "numeric", month: "short" })}
                  </strong>
                  {isToday && <span className="track-date-card__badge">Today</span>}
                  <div className="track-date-card__meta">
                    <span>{day.activity_count} events</span>
                    <span>
                      {day.has_check_in ? `In ${formatTime(day.checkin_time)}` : "No check-in"}
                    </span>
                    <span>
                      {day.has_check_out ? `Out ${formatTime(day.checkout_time)}` : "No check-out"}
                    </span>
                  </div>
                  {day.checkin_place && (
                    <span className="track-date-card__place">{day.checkin_place}</span>
                  )}
                </button>
              );
            })}
          </div>
        )}

        {loading && visibleDays.length > 0 && (
          <p className="track-loading-inline" role="status">Refreshing dates...</p>
        )}
      </section>
    </div>
  );
}
