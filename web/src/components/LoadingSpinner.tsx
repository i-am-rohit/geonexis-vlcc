export function LoadingSpinner({ label = "Loading..." }: { label?: string }) {
  return (
    <div className="spinner-wrap" role="status" aria-live="polite">
      <div className="spinner" />
      {label && <p>{label}</p>}
    </div>
  );
}
