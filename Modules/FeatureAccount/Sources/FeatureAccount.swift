/// Kept as an inert target solely for the existing bootstrap graph. ShapeRoom's production
/// graph no longer references this module and it deliberately exposes no account or provider UI.
public enum FeatureAccountBoundary {
    public static let isBootstrap = false
    public static let isProductionReachable = false
}
