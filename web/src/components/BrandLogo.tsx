interface BrandLogoProps {
  layout?: "stacked" | "inline";
  showText?: boolean;
}

export function BrandLogo({ layout = "stacked", showText = true }: BrandLogoProps) {
  return (
    <div className={`brand-logo brand-logo--${layout}`}>
      <img
        src="/assets/geonexis-logo.png"
        alt="Geonexis"
        className="brand-logo__icon"
        draggable={false}
      />
      {showText && (
        <div className="brand-logo__text-wrap">
          <img
            src="/assets/text-logo.png"
            alt=""
            className="brand-logo__text"
            draggable={false}
          />
        </div>
      )}
    </div>
  );
}
