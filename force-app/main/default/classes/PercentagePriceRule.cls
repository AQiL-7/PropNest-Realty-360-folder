/**
 * @description Abstract base class implementing shared percentage-based adjustment math for pricing rules.
 */
public abstract class PercentagePriceRule implements IPriceRule {
    /**
     * @description Applies the resolved percentage adjustment to currentPrice and rounds to 2 decimals.
     */
    public Decimal apply(Decimal currentPrice, PricingContext ctx) {
        if (currentPrice == null) {
            return 0;
        }
        Decimal pct = resolvePercentage(ctx);
        if (pct == null || pct == 0) {
            return currentPrice.setScale(2, RoundingMode.HALF_UP);
        }
        Decimal factor = 1 + (pct / 100);
        return (currentPrice * factor).setScale(2, RoundingMode.HALF_UP);
    }

    /**
     * @description Returns the percentage to apply for the given context (positive for surcharge, negative for discount).
     */
    public Decimal resolvePercentage(PricingContext ctx) {
        if (ctx == null) {
            return 0;
        }
        return getAppliedPercentage(ctx);
    }

    /**
     * @description Subclasses implement rule-specific logic reading percentages and conditions from PricingContext.
     */
    protected abstract Decimal getAppliedPercentage(PricingContext ctx);

    /**
     * @description Helper to check whether a field value matches a comma-separated list from Custom Metadata.
     */
    protected Boolean matchesCsvValue(String actualValue, String csvList) {
        if (String.isBlank(actualValue) || String.isBlank(csvList)) {
            return false;
        }
        for (String item : csvList.split(',')) {
            if (item.trim().equalsIgnoreCase(actualValue.trim())) {
                return true;
            }
        }
        return false;
    }
}
