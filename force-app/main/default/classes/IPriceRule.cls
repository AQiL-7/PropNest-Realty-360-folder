/**
 * @description Contract for all configurable unit pricing rules in PropNest Realty 360.
 */
public interface IPriceRule {
    /**
     * @description Applies this pricing rule to the running price using the encapsulated context.
     * @param currentPrice Running price in INR before this rule.
     * @param ctx Encapsulated unit, project, opportunity, and rule metadata context.
     * @return Updated price in INR after applying this rule.
     */
    Decimal apply(Decimal currentPrice, PricingContext ctx);
}
