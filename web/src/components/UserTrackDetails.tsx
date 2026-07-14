import { useEffect, useState } from "react";
import { api, ApiError } from "../api/client";
import type { Executive, ExecutiveMeeting, MeetingInsights, UserTrack } from "../types";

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

function sentimentClass(sentiment?: string | null) {
  const value = (sentiment ?? "neutral").toLowerCase();
  if (value.includes("positive")) return "insights-sentiment--positive";
  if (value.includes("negative")) return "insights-sentiment--negative";
  if (value.includes("mixed")) return "insights-sentiment--mixed";
  return "insights-sentiment--neutral";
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
  const [meetings, setMeetings] = useState<ExecutiveMeeting[]>([]);
  const [selectedMeetingId, setSelectedMeetingId] = useState<string | null>(null);
  const [selectedTranscript, setSelectedTranscript] = useState<string | null>(null);
  const [insights, setInsights] = useState<MeetingInsights | null>(null);
  const [loadingTranscript, setLoadingTranscript] = useState(false);
  const [loadingInsights, setLoadingInsights] = useState(false);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [closingCheckIn, setClosingCheckIn] = useState(false);
  const [clearingLogin, setClearingLogin] = useState(false);
  const [clearingLogout, setClearingLogout] = useState(false);
  const [deletingMeeting, setDeletingMeeting] = useState(false);
  const [currentExecutive, setCurrentExecutive] = useState(executive);
  const today = new Date().toISOString().slice(0, 10);
  const isToday = filterDate === today;
  const todayCheckin = track?.checkins[0];

  async function loadTrack(dateValue = filterDate) {
    setLoading(true);
    setError(null);
    setSelectedMeetingId(null);
    setSelectedTranscript(null);
    setInsights(null);
    try {
      const [trackResponse, meetingsResponse] = await Promise.all([
        api.getUserTrack(accessToken, executive.id, dateValue),
        api.listExecutiveMeetings(accessToken, executive.id, dateValue),
      ]);
      setTrack(trackResponse.data);
      setMeetings(meetingsResponse.data.meetings ?? []);
      setCurrentExecutive(trackResponse.data.user);
      onExecutiveUpdated?.(trackResponse.data.user);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to load tracking");
    } finally {
      setLoading(false);
    }
  }

  async function openTranscript(meetingId: string, status: string) {
    setSelectedMeetingId(meetingId);
    setLoadingTranscript(true);
    setSelectedTranscript(null);
    setInsights(null);
    setError(null);
    if (status !== "completed") {
      setSelectedTranscript("Meeting is still in progress. Transcript will be available after the executive ends the meeting.");
      setLoadingTranscript(false);
      return;
    }
    try {
      const response = await api.getMeetingTranscript(accessToken, meetingId);
      setSelectedTranscript(response.data.transcript_text);
    } catch (err) {
      if (err instanceof ApiError && err.status === 404) {
        setSelectedTranscript("No transcript available for this meeting yet.");
      } else {
        setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to load transcript");
      }
    } finally {
      setLoadingTranscript(false);
    }
  }

  async function loadInsights(meetingId: string, refresh = false) {
    setLoadingInsights(true);
    setError(null);
    try {
      const response = refresh
        ? await api.generateMeetingInsights(accessToken, meetingId, true)
        : await api.generateMeetingInsights(accessToken, meetingId, false);
      setInsights(response.data);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to generate insights");
    } finally {
      setLoadingInsights(false);
    }
  }

  async function handleDeleteMeeting(meetingId: string) {
    if (
      !window.confirm(
        "Delete this meeting transcript? This cannot be undone.",
      )
    ) {
      return;
    }
    setDeletingMeeting(true);
    setError(null);
    try {
      await api.deleteMeeting(accessToken, meetingId);
      if (selectedMeetingId === meetingId) {
        setSelectedMeetingId(null);
        setSelectedTranscript(null);
        setInsights(null);
      }
      await loadTrack(filterDate);
    } catch (err) {
      setError(err instanceof ApiError || err instanceof Error ? err.message : "Failed to delete transcript");
    } finally {
      setDeletingMeeting(false);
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
      onExecutiveUpdated?.(response.data);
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
      onExecutiveUpdated?.(response.data);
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
    <div className="track-details">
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

          <section className="track-panel glass-card">
            <h3>Meeting Transcripts</h3>
            {meetings.length === 0 ? (
              <p className="track-empty">No meetings recorded for this date.</p>
            ) : (
              <ul className="checkin-list">
                {meetings.map((meeting) => (
                  <li key={meeting.id} className="checkin-item">
                    <div>
                      <span className="checkin-label">{meeting.customer_name ?? "Customer"}</span>
                      <strong>
                        {meeting.start_time ?? "—"}
                        {meeting.end_time ? ` – ${meeting.end_time}` : ""}
                      </strong>
                      <span className="checkin-place">Status: {meeting.status}</span>
                    </div>
                    <div className="checkin-item-actions">
                      <button
                        type="button"
                        className="ghost close-check-btn"
                        onClick={() => void openTranscript(meeting.id, meeting.status)}
                      >
                        {meeting.status === "completed" ? "View transcript" : "View status"}
                      </button>
                      <button
                        type="button"
                        className="ghost reset-session-btn"
                        disabled={deletingMeeting}
                        onClick={() => void handleDeleteMeeting(meeting.id)}
                      >
                        {deletingMeeting && selectedMeetingId === meeting.id ? "Deleting..." : "Delete transcript"}
                      </button>
                    </div>
                  </li>
                ))}
              </ul>
            )}
            {selectedMeetingId && (
              <div className="track-transcript-viewer">
                <div className="track-transcript-toolbar">
                  <h4>Transcript</h4>
                  <div className="track-transcript-actions">
                    <button
                      type="button"
                      className="btn-primary insights-btn"
                      disabled={loadingInsights || loadingTranscript || !selectedTranscript}
                      onClick={() => void loadInsights(selectedMeetingId, Boolean(insights))}
                    >
                      {loadingInsights ? "Analyzing..." : insights ? "Refresh Insights" : "Insights"}
                    </button>
                    <button
                      type="button"
                      className="ghost reset-session-btn"
                      disabled={deletingMeeting}
                      onClick={() => void handleDeleteMeeting(selectedMeetingId)}
                    >
                      {deletingMeeting ? "Deleting..." : "Delete transcript"}
                    </button>
                    {insights?.open_web_ui_url && (
                      <a
                        className="ghost insights-open-webui"
                        href={insights.open_web_ui_url}
                        target="_blank"
                        rel="noreferrer"
                      >
                        Open WebUI
                      </a>
                    )}
                  </div>
                </div>
                {loadingTranscript ? (
                  <p className="track-loading">Loading transcript...</p>
                ) : (
                  <pre className="track-transcript-text">{selectedTranscript ?? "No transcript available."}</pre>
                )}

                {loadingInsights && (
                  <div className="track-insights-panel track-insights-panel--loading">
                    <p className="track-loading">Generating AI insights with Ollama...</p>
                  </div>
                )}

                {!loadingInsights && insights && (
                  <div className="track-insights-panel glass-card">
                    <div className="track-insights-header">
                      <div>
                        <h4>AI Insights</h4>
                        <p className="track-insights-meta">
                          Powered by {insights.provider ?? "Ollama"}
                          {insights.model ? ` · ${insights.model}` : ""}
                          {insights.cached ? " · cached" : ""}
                        </p>
                      </div>
                      {insights.sentiment && (
                        <span className={`insights-sentiment ${sentimentClass(insights.sentiment)}`}>
                          {insights.sentiment}
                        </span>
                      )}
                    </div>

                    <div className="insights-block">
                      <span className="insights-label">Summary</span>
                      <p>{insights.summary}</p>
                    </div>

                    {insights.key_insights.length > 0 && (
                      <div className="insights-block">
                        <span className="insights-label">Key Insights</span>
                        <ul className="insights-list">
                          {insights.key_insights.map((item) => (
                            <li key={item}>{item}</li>
                          ))}
                        </ul>
                      </div>
                    )}

                    {insights.mom && (
                      <div className="insights-block">
                        <span className="insights-label">Minutes of Meeting</span>
                        <pre className="insights-pre">{insights.mom}</pre>
                      </div>
                    )}

                    {insights.action_items.length > 0 && (
                      <div className="insights-block">
                        <span className="insights-label">Action Items</span>
                        <ul className="insights-list">
                          {insights.action_items.map((item) => (
                            <li key={item}>{item}</li>
                          ))}
                        </ul>
                      </div>
                    )}

                    {insights.follow_up && (
                      <div className="insights-block">
                        <span className="insights-label">Follow-up</span>
                        <p>{insights.follow_up}</p>
                      </div>
                    )}
                  </div>
                )}
              </div>
            )}
          </section>
        </div>
      )}
    </div>
  );
}
