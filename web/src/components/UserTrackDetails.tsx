import { useEffect, useState } from "react";
import { api, ApiError } from "../api/client";
import type { Executive, UserTrack } from "../types";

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
  return "";
}

function routeSourceLabel(source: string) {
  if (source === "check_in") return "Login";
  if (source === "check_out") return "Logout";
  if (source === "track") return "Travel";
  return source;
}

interface UserTrackDetailsProps {
  executive: Executive;
  accessToken: string;
  filterDate: string;
  onExecutiveUpdated?: (executive: Executive) => void;
}

export function UserTrackDetails({
  executive,
  accessToken,
  filterDate,
  onExecutiveUpdated,
}: UserTrackDetailsProps) {
  const [track, setTrack] = useState<UserTrack | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [closingCheckIn, setClosingCheckIn] = useState(false);
  const [currentExecutive, setCurrentExecutive] = useState(executive);

  async function loadTrack(dateValue = filterDate) {
    setLoading(true);
    setError(null);
    try {
      const response = await api.getUserTrack(accessToken, executive.id, dateValue);
      setTrack(response.data);
      setCurrentExecutive(response.data.user);
      onExecutiveUpdated?.(response.data.user);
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
      onExecutiveUpdated?.(response.data);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to close check-in");
    } finally {
      setClosingCheckIn(false);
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
    <div className="track-details">
      <div className="track-summary">
        <div className="track-stat">
          <span>Login Time</span>
          <strong>{formatDateTime(track?.checkins[0]?.checkin_time)}</strong>
        </div>
        <div className="track-stat">
          <span>Login Place</span>
          <strong>{loginPlace ?? "—"}</strong>
        </div>
        <div className="track-stat">
          <span>Logout Time</span>
          <strong>{formatDateTime(track?.checkins[0]?.checkout_time)}</strong>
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
        <div className="track-stat">
          <span>Last Login</span>
          <strong>{formatDateTime(currentExecutive.last_login)}</strong>
        </div>
        <div className="track-stat">
          <span>Last Logout</span>
          <strong>{formatDateTime(currentExecutive.last_logout)}</strong>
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
          <section className="track-panel glass-card">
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

          <section className="track-panel glass-card">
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

          <section className="track-panel track-panel--route glass-card">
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
    </div>
  );
}
