import { useCallback, useEffect, useMemo, useState } from "react";
import { ExecutiveTable } from "../components/ManagerComponents";
import { LoadingSpinner } from "../components/LoadingSpinner";
import type { Executive } from "../types";

interface ManagerTeamPageProps {
  manager: Executive;
  executives: Executive[];
  onBack: () => void;
  onSelectExecutive: (executive: Executive) => void;
}

function isAssignedToManager(executive: Executive, managerId: string) {
  if (executive.manager_ids?.includes(managerId)) return true;
  return executive.manager_id === managerId;
}

export function ManagerTeamPage({
  manager,
  executives,
  onBack,
  onSelectExecutive,
}: ManagerTeamPageProps) {
  const [teamExecutives, setTeamExecutives] = useState<Executive[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const loadTeam = useCallback(() => {
    setLoading(true);
    setError(null);
    const assigned = executives.filter(
      (user) => user.role === "executive" && isAssignedToManager(user, manager.id),
    );
    setTeamExecutives(assigned);
    setLoading(false);
  }, [executives, manager.id]);

  useEffect(() => {
    loadTeam();
  }, [loadTeam]);

  const stats = useMemo(() => {
    const active = teamExecutives.filter((executive) => executive.is_active).length;
    const checkedIn = teamExecutives.filter((executive) => executive.is_checked_in).length;
    return {
      total: teamExecutives.length,
      active,
      checkedIn,
    };
  }, [teamExecutives]);

  return (
    <div className="track-page">
      <header className="track-page__header">
        <button type="button" className="ghost track-page__back" onClick={onBack}>
          ← Back to directory
        </button>
        <div className="track-page__header-main">
          <div className="track-page__hero">
            <div className="track-page__avatar">{manager.full_name.slice(0, 2).toUpperCase()}</div>
            <div>
              <p className="page-breadcrumb">Dashboard / Manager team</p>
              <h1 className="track-page__title">{manager.full_name}</h1>
              <p className="track-page__subtitle">
                {manager.employee_id} · {manager.email}
              </p>
              <p className="track-page__hint">
                Assign executives from the Executives tab using each row&apos;s manager dropdown.
              </p>
            </div>
          </div>
        </div>
      </header>

      <section className="stats-grid">
        <article className="stat-card glass-card">
          <span className="stat-label">Assigned Executives</span>
          <strong className="stat-value">{stats.total}</strong>
        </article>
        <article className="stat-card glass-card">
          <span className="stat-label">Active</span>
          <strong className="stat-value stat-value--success">{stats.active}</strong>
        </article>
        <article className="stat-card glass-card">
          <span className="stat-label">Checked In Now</span>
          <strong className="stat-value">{stats.checkedIn}</strong>
        </article>
      </section>

      <section className="panel glass-card animate-in">
        <div className="panel-header">
          <div>
            <h2>Executive Activity</h2>
            <p className="panel-subtitle">
              {teamExecutives.length === 0
                ? "No executives assigned to this manager yet."
                : "Click an executive row to view attendance, routes, and daily activity."}
            </p>
          </div>
        </div>

        {loading && <LoadingSpinner label="Loading team activity..." />}
        {error && (
          <div className="alert alert-error" role="alert">
            {error}
          </div>
        )}
        {!loading && !error && teamExecutives.length === 0 ? (
          <div className="empty-state manage-empty">
            <div className="empty-state__icon">👥</div>
            <h3>No assigned executives</h3>
            <p>
              Go to Dashboard → Executives and use the manager dropdown on each executive row to assign
              them here. An executive can be assigned to multiple managers.
            </p>
          </div>
        ) : (
          !loading &&
          !error && (
            <ExecutiveTable
              executives={teamExecutives}
              totalCount={teamExecutives.length}
              onSelectExecutive={onSelectExecutive}
              hideCreateAction
            />
          )
        )}
      </section>
    </div>
  );
}
