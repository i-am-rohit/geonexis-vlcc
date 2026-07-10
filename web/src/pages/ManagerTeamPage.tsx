import { useMemo } from "react";
import { ExecutiveTable } from "../components/ManagerComponents";
import type { Executive } from "../types";

interface ManagerTeamPageProps {
  manager: Executive;
  executives: Executive[];
  onBack: () => void;
  onSelectExecutive: (executive: Executive) => void;
}

export function ManagerTeamPage({
  manager,
  executives,
  onBack,
  onSelectExecutive,
}: ManagerTeamPageProps) {
  const teamExecutives = useMemo(
    () => executives.filter((user) => user.role === "executive" && user.manager_id === manager.id),
    [executives, manager.id],
  );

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
                Executive activity for this manager&apos;s field team — select an executive to open full track details.
              </p>
            </div>
          </div>
        </div>
      </header>

      <section className="stats-grid">
        <article className="stat-card glass-card">
          <span className="stat-label">Team Executives</span>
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
                ? "No executives are assigned to this manager yet."
                : "Click an executive row to view attendance, routes, and daily activity."}
            </p>
          </div>
        </div>

        {teamExecutives.length === 0 ? (
          <div className="empty-state manage-empty">
            <div className="empty-state__icon">👥</div>
            <h3>No assigned executives</h3>
            <p>
              Assign executives to this manager when creating or editing executive accounts in Manage Accounts.
            </p>
          </div>
        ) : (
          <ExecutiveTable
            executives={teamExecutives}
            totalCount={teamExecutives.length}
            onSelectExecutive={onSelectExecutive}
            hideCreateAction
          />
        )}
      </section>
    </div>
  );
}
