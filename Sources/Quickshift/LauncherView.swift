import AppKit
import QuickshiftCore
import SwiftUI

enum LauncherLayout {
    static let width: CGFloat = 640
    static let searchBarHeight: CGFloat = 56
    static let footerDividerHeight: CGFloat = 0.5
    static let rowHeight: CGFloat = 46
    static let rowSpacing: CGFloat = 2
    static let footerHeight: CGFloat = 32
    static let emptyStateHeight: CGFloat = 62
    static let maxVisibleRows: Int = 8
    static let listVerticalPadding: CGFloat = 8

    // Fixed transparent margins keep the panel frame constant (zero resize flicker)
    // while giving Liquid Glass & ambient shadow generous unclipped breathing room.
    static let shadowHorizontalPadding: CGFloat = 44
    static let shadowTopPadding: CGFloat = 26
    static let shadowBottomPadding: CGFloat = 60

    static var windowWidth: CGFloat {
        width + shadowHorizontalPadding * 2
    }

    static var maxCardHeight: CGFloat {
        LauncherTheme.maxTopAreaHeight
            + searchBarHeight
            + LauncherTheme.maxDividerHeight
            + listHeight(for: maxVisibleRows)
            + footerDividerHeight
            + footerHeight
    }

    static var windowHeight: CGFloat {
        maxCardHeight + shadowTopPadding + shadowBottomPadding
    }

    static func listHeight(for matchCount: Int) -> CGFloat {
        let visibleCount = min(matchCount, maxVisibleRows)
        guard visibleCount > 0 else { return 0 }
        let rowBodyHeight = rowHeight - rowSpacing
        return CGFloat(visibleCount) * rowBodyHeight
            + CGFloat(visibleCount - 1) * rowSpacing
            + listVerticalPadding * 2
    }

    static func desiredHeight(
        matchCount: Int,
        showEmptyState: Bool,
        showFooter: Bool,
        theme: LauncherTheme
    ) -> CGFloat {
        let header = theme.topAreaHeight + searchBarHeight
        if showEmptyState {
            return header + theme.dividerHeight + emptyStateHeight
        }
        guard matchCount > 0 else {
            return header
        }
        let footer = showFooter ? (footerDividerHeight + footerHeight) : 0
        return header + theme.dividerHeight + listHeight(for: matchCount) + footer
    }
}

struct LauncherView: View {
    @Bindable var viewModel: LauncherViewModel
    var onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    @State private var hoveredID: String?

    private var theme: LauncherTheme { viewModel.theme }

    private var hasQuery: Bool {
        !viewModel.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var showEmptyState: Bool {
        hasQuery && viewModel.matches.isEmpty && !viewModel.isScanning
    }

    private var showList: Bool {
        !viewModel.matches.isEmpty
    }

    private var showFooter: Bool {
        viewModel.selectedMatch != nil
    }

    var body: some View {
        let cardHeight = LauncherLayout.desiredHeight(
            matchCount: viewModel.matches.count,
            showEmptyState: showEmptyState,
            showFooter: showFooter,
            theme: theme
        )
        let cardShape = RoundedRectangle(cornerRadius: theme.cornerRadius, style: .continuous)

        VStack(spacing: 0) {
            themeTopArea
            searchBar

            if showList {
                themeDivider
                resultsList
                if showFooter {
                    footerDivider
                    footerBar
                }
            } else if showEmptyState {
                themeDivider
                emptyState
            }
        }
        .frame(width: LauncherLayout.width, height: cardHeight, alignment: .top)
        .background(liveryBackground(shape: cardShape))
        .clipShape(cardShape)
        .overlay(specularBorder(shape: cardShape))
        // Zero-animation transaction keeps rapid typing & theme switching crisp with zero jitter.
        .transaction { transaction in
            transaction.animation = nil
        }
    }

    // MARK: - Top Header per Theme

    @ViewBuilder
    private var themeTopArea: some View {
        switch theme {
        case .z2x3, .z2:
            championTopStripe
        case .z1:
            shiftLightBar
        case .z3:
            wsbkTimingHeader
        case .z4:
            EmptyView()
        }
    }

    /// Z2 / Z2xZ3 signature top livery strip: Lava Red (68%) + Racing White (14%) + Carbon tint.
    private var championTopStripe: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                Rectangle()
                    .fill(LauncherTheme.lavaRed)
                    .frame(width: proxy.size.width * 0.68)
                Rectangle()
                    .fill(colorScheme == .dark ? LauncherTheme.raceWhite : Color(red: 0.14, green: 0.15, blue: 0.18))
                    .frame(width: proxy.size.width * 0.14)
                Rectangle()
                    .fill(colorScheme == .dark ? Color.white.opacity(0.18) : Color.black.opacity(0.12))
            }
        }
        .frame(height: theme.topAreaHeight)
        .allowsHitTesting(false)
    }

    /// Z1 16-segment skewed RPM shift-light sweep driven by query length.
    private var shiftLightBar: some View {
        let total = 16
        let active = min(total, max(4, viewModel.query.count * 3 + 3))
        let isDark = colorScheme == .dark

        return HStack(spacing: 3) {
            ForEach(0..<total, id: \.self) { index in
                let fill: Color = if index < active {
                    if index >= 13 {
                        LauncherTheme.lavaRed
                    } else if index >= 10 {
                        LauncherTheme.shiftAmber
                    } else if index >= 5 {
                        LauncherTheme.bladeLightBlue
                    } else {
                        LauncherTheme.bladeBlue
                    }
                } else {
                    isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
                }

                Rectangle()
                    .fill(fill)
                    .frame(height: 3)
                    .modifier(CenteredShear(slope: LauncherTheme.shearSlope))
                    .shadow(color: index < active && index >= 13 ? LauncherTheme.lavaRed.opacity(0.75) : .clear, radius: 3)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 3)
        .frame(height: theme.topAreaHeight)
        .allowsHitTesting(false)
    }

    /// Z3 WorldSSP live timing header bar (also acts as drag grip).
    private var wsbkTimingHeader: some View {
        ZStack {
            GeometryReader { proxy in
                HStack(spacing: 0) {
                    Rectangle()
                        .fill(
                            LinearGradient(
                                colors: [LauncherTheme.lavaRed, Color(red: 0.78, green: 0.086, blue: 0.133)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: proxy.size.width * 0.34)
                    Rectangle()
                        .fill(colorScheme == .dark ? Color(red: 0.078, green: 0.090, blue: 0.110).opacity(0.92) : Color(red: 0.12, green: 0.13, blue: 0.16))
                }
            }

            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Text("WorldSSP")
                        .font(.system(size: 11.5, weight: .black))
                        .italic()
                        .foregroundStyle(Color.white)
                    Text("820RR-RS")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color.white.opacity(0.82))
                }
                .allowsHitTesting(false)

                Spacer()

                HStack(spacing: 6) {
                    Circle()
                        .fill(LauncherTheme.sectorGreen)
                        .frame(width: 6, height: 6)
                    Text("LIVE · \(viewModel.matches.count)")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.84))
                }
                .allowsHitTesting(false)
            }
            .padding(.horizontal, 18)
        }
        .frame(height: theme.topAreaHeight)
        .background(WindowDragArea())
    }

    // MARK: - Card Background & Border

    @ViewBuilder
    private func liveryBackground(shape: RoundedRectangle) -> some View {
        let isDark = colorScheme == .dark
        ZStack {
            if reduceTransparency {
                isDark ? theme.solidBaseDark : LauncherTheme.raceWhite
            } else if isDark {
                theme.solidBaseDark.opacity(theme == .z4 ? 0.54 : 0.56)

                switch theme {
                case .z1:
                    RadialGradient(
                        colors: [LauncherTheme.bladeBlue.opacity(0.24), .clear],
                        center: UnitPoint(x: 0.08, y: 0.0),
                        startRadius: 0,
                        endRadius: 340
                    )
                    LinearGradient(
                        colors: [
                            Color(red: 0.65, green: 0.83, blue: 1.0).opacity(0.11),
                            Color.white.opacity(0.025),
                            Color.black.opacity(0.18),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                case .z2x3, .z2:
                    Image(nsImage: LauncherTheme.carbonTileImage)
                        .resizable(resizingMode: .tile)
                        .opacity(0.75)
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.085),
                            Color.white.opacity(0.02),
                            Color.black.opacity(0.20),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                case .z3:
                    Image(nsImage: LauncherTheme.brushedTileImage)
                        .resizable(resizingMode: .tile)
                        .opacity(0.55)
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.10),
                            Color.white.opacity(0.02),
                            Color.black.opacity(0.20),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                case .z4:
                    Image(nsImage: LauncherTheme.brushedTileImage)
                        .resizable(resizingMode: .tile)
                        .opacity(0.85)
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.17),
                            Color(red: 0.89, green: 0.92, blue: 0.96).opacity(0.055),
                            Color.black.opacity(0.20),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            } else {
                LauncherTheme.raceWhite.opacity(0.62)
                if theme == .z1 {
                    RadialGradient(
                        colors: [LauncherTheme.bladeBlue.opacity(0.12), .clear],
                        center: UnitPoint(x: 0.08, y: 0.0),
                        startRadius: 0,
                        endRadius: 340
                    )
                }
                Image(nsImage: theme.showsFairingStripes ? LauncherTheme.carbonTileImage : LauncherTheme.brushedTileImage)
                    .resizable(resizingMode: .tile)
                    .opacity(0.20)
            }

            if theme.showsFairingStripes {
                FairingStripesShape()
                    .allowsHitTesting(false)
                    .opacity(isDark ? 1.0 : 0.72)
            }
        }
        .clipShape(shape)
        .allowsHitTesting(false)
    }

    private func specularBorder(shape: RoundedRectangle) -> some View {
        let isDark = colorScheme == .dark
        let lineWidth: CGFloat = colorSchemeContrast == .increased ? 1.3 : 1.0
        return shape.strokeBorder(
            LinearGradient(
                stops: theme.borderGradientStops(
                    isDark: isDark,
                    increasedContrast: colorSchemeContrast == .increased
                ),
                startPoint: .top,
                endPoint: .bottom
            ),
            lineWidth: lineWidth
        )
        .allowsHitTesting(false)
    }

    // MARK: - Search Bar

    private var searchBar: some View {
        HStack(spacing: 13) {
            searchLeadingMark
                .allowsHitTesting(false)

            SearchInputField(
                text: $viewModel.query,
                placeholder: L10n.shared.searchPlaceholder,
                focusRequestToken: viewModel.focusRequestToken,
                cursorColor: theme.cursorNSColor,
                onMoveUp: { viewModel.moveSelection(by: -1) },
                onMoveDown: { viewModel.moveSelection(by: 1) },
                onSubmit: { viewModel.launchSelected() },
                onRevealInFinder: { viewModel.revealSelectedInFinder() },
                onCancel: onDismiss,
                onRefresh: { viewModel.reloadApps(invalidateIcons: true, showFeedback: true) },
                onCopyPath: { viewModel.copySelectedPath() },
                onCycleTheme: { viewModel.cycleTheme() },
                onQuickLaunch: { viewModel.launchMatch(atOneBasedIndex: $0) }
            )
            .frame(height: 28)

            trailingAccessory
        }
        .padding(.horizontal, 18)
        .frame(height: LauncherLayout.searchBarHeight)
        .background(WindowDragArea())
    }

    @ViewBuilder
    private var searchLeadingMark: some View {
        switch theme {
        case .z2x3, .z2:
            Text("53")
                .font(.system(size: 14.5, weight: .black, design: .rounded))
                .italic()
                .monospacedDigit()
                .foregroundStyle(LauncherTheme.carbonInk)
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(LauncherTheme.raceWhite)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(LauncherTheme.lavaRed, lineWidth: 1.5)
                )
                .modifier(CenteredShear(slope: LauncherTheme.shearSlope))
                .fixedSize()
        case .z1:
            ZXBladeEmblem()
                .frame(width: 26, height: 26)
        case .z3:
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.84) : Color.primary.opacity(0.72))
                .frame(width: 24, height: 24)
        case .z4:
            HStack(spacing: 3.5) {
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(LauncherTheme.bladeBlue)
                    .frame(width: 3.5, height: 20)
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(LauncherTheme.lavaRed)
                    .frame(width: 3.5, height: 20)
            }
            .modifier(CenteredShear(slope: LauncherTheme.shearSlope))
            .padding(.horizontal, 3)
        }
    }

    @ViewBuilder
    private var trailingAccessory: some View {
        if !viewModel.query.isEmpty {
            Button {
                viewModel.query = ""
                viewModel.focusRequestToken &+= 1
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.48) : Color.primary.opacity(0.38))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(L10n.shared.clearTooltip)
        } else if viewModel.isScanning {
            ProgressView()
                .controlSize(.small)
                .allowsHitTesting(false)
        } else {
            searchTrailingBadge
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var searchTrailingBadge: some View {
        switch theme {
        case .z2x3, .z2:
            Text("ZXMOTO")
                .font(.system(size: 11.5, weight: .heavy))
                .italic()
                .tracking(0.6)
                .foregroundStyle(LauncherTheme.raceWhite)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(LauncherTheme.lavaRed)
                )
                .modifier(CenteredShear(slope: LauncherTheme.shearSlope))
                .fixedSize()
        case .z1:
            Text("820RR")
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundStyle(colorScheme == .dark ? LauncherTheme.bladeLightBlue : LauncherTheme.bladeBlue)
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(LauncherTheme.bladeBlue.opacity(0.18))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .strokeBorder(LauncherTheme.bladeBlue.opacity(0.55), lineWidth: 0.75)
                )
                .modifier(CenteredShear(slope: LauncherTheme.shearSlope))
                .fixedSize()
        case .z3:
            Text("FL")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(colorScheme == .dark ? Color(red: 0.91, green: 0.84, blue: 1.0) : LauncherTheme.sectorPurple)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(LauncherTheme.sectorPurple.opacity(0.22))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .strokeBorder(LauncherTheme.sectorPurple.opacity(0.55), lineWidth: 0.75)
                )
                .fixedSize()
        case .z4:
            HStack(spacing: 5.5) {
                Circle()
                    .fill(LauncherTheme.lavaRed)
                    .frame(width: 5.5, height: 5.5)
                Text("\(viewModel.totalAppCount)")
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.58) : Color.primary.opacity(0.50))
            }
        }
    }

    // MARK: - Divider

    @ViewBuilder
    private var themeDivider: some View {
        let isDark = colorScheme == .dark
        switch theme {
        case .z2x3, .z2:
            Rectangle()
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: LauncherTheme.lavaRed.opacity(0.78), location: 0.0),
                            .init(color: (isDark ? LauncherTheme.raceWhite : Color.black).opacity(0.38), location: 0.45),
                            .init(color: (isDark ? Color.white : Color.black).opacity(0.12), location: 1.0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: theme.dividerHeight)
                .padding(.horizontal, 16)
                .allowsHitTesting(false)
        case .z1:
            Rectangle()
                .fill(
                    LinearGradient(
                        stops: [
                            .init(color: LauncherTheme.bladeBlue.opacity(0.75), location: 0.0),
                            .init(color: (isDark ? Color.white : Color.black).opacity(0.22), location: 0.55),
                            .init(color: LauncherTheme.lavaRed.opacity(0.58), location: 1.0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: theme.dividerHeight)
                .padding(.horizontal, 16)
                .allowsHitTesting(false)
        case .z3:
            let ratio = min(1.0, max(0.22, Double(viewModel.query.count) * 0.20 + 0.22))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle().fill(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                    Rectangle()
                        .fill(
                            LinearGradient(
                                stops: [
                                    .init(color: LauncherTheme.bladeBlue, location: 0.0),
                                    .init(color: LauncherTheme.sectorPurple, location: 0.60),
                                    .init(color: LauncherTheme.lavaRed, location: 1.0),
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: proxy.size.width * ratio)
                }
            }
            .frame(height: theme.dividerHeight)
            .allowsHitTesting(false)
        case .z4:
            Rectangle()
                .fill(isDark ? Color.white.opacity(0.22) : Color.black.opacity(0.10))
                .frame(height: theme.dividerHeight)
                .padding(.horizontal, 20)
                .allowsHitTesting(false)
        }
    }

    // MARK: - Results List

    private var resultsList: some View {
        let visibleHeight = LauncherLayout.listHeight(for: viewModel.matches.count)

        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: viewModel.matches.count > LauncherLayout.maxVisibleRows) {
                VStack(spacing: LauncherLayout.rowSpacing) {
                    ForEach(Array(viewModel.matches.enumerated()), id: \.element.id) { index, match in
                        AppRowView(
                            theme: theme,
                            position: index + 1,
                            item: match.item,
                            subtitle: match.item.subtitle(
                                hasDuplicateDisplayName: viewModel.duplicateDisplayNames.contains(match.item.displayName.lowercased())
                            ),
                            isSelected: index == viewModel.selectedIndex,
                            isHovered: hoveredID == match.id,
                            isRunning: viewModel.isRunning(match.item),
                            shortcutNumber: index < 9 ? index + 1 : nil,
                            colorScheme: colorScheme
                        )
                        .id(match.id)
                        .onHover { hovering in
                            hoveredID = hovering ? match.id : (hoveredID == match.id ? nil : hoveredID)
                        }
                        .onTapGesture {
                            viewModel.select(index: index)
                            viewModel.launch(item: match.item)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, LauncherLayout.listVerticalPadding)
            }
            .frame(height: visibleHeight)
            .onChange(of: viewModel.scrollToTopToken) { _, _ in
                if let first = viewModel.matches.first {
                    proxy.scrollTo(first.id, anchor: .top)
                }
            }
            .onChange(of: viewModel.scrollToSelectionToken) { _, _ in
                if let selected = viewModel.selectedMatch {
                    proxy.scrollTo(selected.id)
                }
            }
        }
    }

    private var emptyState: some View {
        HStack(spacing: 10) {
            Image(systemName: "app.dashed")
                .font(.system(size: 16))
                .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.45) : Color.primary.opacity(0.40))
                .allowsHitTesting(false)
            Text(L10n.shared.noMatchesTitle)
                .font(.system(size: 14))
                .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.75) : Color.primary.opacity(0.68))
                .allowsHitTesting(false)
            Spacer()
            Button(L10n.shared.rescanButton) {
                viewModel.reloadApps(invalidateIcons: true, showFeedback: true)
            }
            .font(.system(size: 12, weight: .semibold))
            .buttonStyle(.plain)
            .foregroundStyle(theme.accentColor)
        }
        .padding(.horizontal, 20)
        .frame(height: LauncherLayout.emptyStateHeight)
        .background(WindowDragArea())
    }

    // MARK: - Footer

    private var footerBar: some View {
        let isDark = colorScheme == .dark
        return HStack(spacing: 12) {
            if let banner = viewModel.statusBanner {
                Label(banner, systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(isDark ? Color.white.opacity(0.86) : Color.primary.opacity(0.76))
                    .allowsHitTesting(false)
            } else if let selected = viewModel.selectedMatch {
                Text(compactPath(for: selected.item.url))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(isDark ? Color.white.opacity(0.54) : Color.primary.opacity(0.48))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .allowsHitTesting(false)
            }

            Spacer(minLength: 12)

            HStack(spacing: 10) {
                keyHint(keys: "↵", label: L10n.shared.footerOpen)
                keyHint(keys: "⌘↵", label: L10n.shared.footerReveal)
                keyHint(keys: "⌘T", label: theme.shortCode)
            }
            .allowsHitTesting(false)
        }
        .padding(.horizontal, 18)
        .frame(height: LauncherLayout.footerHeight)
        .background(
            ZStack {
                (isDark ? Color.black.opacity(theme == .z4 ? 0.16 : 0.28) : Color.black.opacity(0.03))
                    .allowsHitTesting(false)
                WindowDragArea()
            }
        )
    }

    private func keyHint(keys: String, label: String) -> some View {
        let isDark = colorScheme == .dark
        return HStack(spacing: 4.5) {
            Text(keys)
                .font(.system(size: 10.5, weight: .medium, design: .rounded))
                .foregroundStyle(isDark ? Color.white.opacity(0.80) : Color.primary.opacity(0.72))
                .padding(.horizontal, 4.5)
                .padding(.vertical, 1.5)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.06))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08), lineWidth: 0.5)
                )
            Text(label)
                .font(.system(size: 11))
                .foregroundStyle(isDark ? Color.white.opacity(0.56) : Color.primary.opacity(0.52))
        }
    }

    private var footerDivider: some View {
        Rectangle()
            .fill(colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08))
            .frame(height: LauncherLayout.footerDividerHeight)
            .allowsHitTesting(false)
    }

    private func compactPath(for url: URL) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let path = url.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

// MARK: - Vector Emblems & Helpers

/// Minimal geometric Z/X blade emblem inspired by ZXMOTO's diagonal-cut logo.
private struct ZXBladeEmblem: View {
    var body: some View {
        Canvas { ctx, size in
            let rect = CGRect(origin: .zero, size: size).insetBy(dx: 1.5, dy: 1.5)
            let circle = Path(ellipseIn: rect)
            ctx.fill(circle, with: .color(LauncherTheme.bladeBlue.opacity(0.20)))
            ctx.stroke(circle, with: .color(LauncherTheme.bladeBlue), lineWidth: 1.35)

            var zPath = Path()
            zPath.move(to: CGPoint(x: size.width * 0.30, y: size.height * 0.34))
            zPath.addLine(to: CGPoint(x: size.width * 0.70, y: size.height * 0.34))
            zPath.addLine(to: CGPoint(x: size.width * 0.39, y: size.height * 0.66))
            zPath.addLine(to: CGPoint(x: size.width * 0.70, y: size.height * 0.66))
            ctx.stroke(zPath, with: .color(.white), style: StrokeStyle(lineWidth: 2.0, lineCap: .square, lineJoin: .miter))

            var slash = Path()
            slash.move(to: CGPoint(x: size.width * 0.37, y: size.height * 0.34))
            slash.addLine(to: CGPoint(x: size.width * 0.63, y: size.height * 0.66))
            ctx.stroke(slash, with: .color(LauncherTheme.bladeBlue), style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
        }
        .drawingGroup()
    }
}

/// Diagonal red + white fairing speed stripes along the right flank of Z2 / Z2xZ3.
private struct FairingStripesShape: View {
    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let slant = h * 0.42

            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: w * 0.78, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.90, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.90 - slant, y: h))
                    path.addLine(to: CGPoint(x: w * 0.78 - slant, y: h))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            LauncherTheme.lavaRed.opacity(0.24),
                            LauncherTheme.lavaRed.opacity(0.09),
                        ],
                        startPoint: .topTrailing,
                        endPoint: .bottomLeading
                    )
                )

                Path { path in
                    path.move(to: CGPoint(x: w * 0.905, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.942, y: 0))
                    path.addLine(to: CGPoint(x: w * 0.942 - slant, y: h))
                    path.addLine(to: CGPoint(x: w * 0.905 - slant, y: h))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            LauncherTheme.raceWhite.opacity(0.11),
                            LauncherTheme.raceWhite.opacity(0.03),
                        ],
                        startPoint: .topTrailing,
                        endPoint: .bottomLeading
                    )
                )
            }
        }
    }
}

private struct CenteredShear: GeometryEffect {
    var slope: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let tx = -slope * (size.height / 2)
        return ProjectionTransform(CGAffineTransform(a: 1, b: 0, c: slope, d: 1, tx: tx, ty: 0))
    }
}

private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView {
        WindowDragNSView()
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

private final class WindowDragNSView: NSView {
    override var mouseDownCanMoveWindow: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }
}

// MARK: - Row View

private struct AppRowView: View {
    let theme: LauncherTheme
    let position: Int
    let item: AppItem
    let subtitle: String?
    let isSelected: Bool
    let isHovered: Bool
    let isRunning: Bool
    let shortcutNumber: Int?
    let colorScheme: ColorScheme

    var body: some View {
        let isDark = colorScheme == .dark
        let _ = IconCache.shared.revision

        return HStack(spacing: 11) {
            if theme.usesPositionBadges {
                positionBadge(isDark: isDark)
            } else if theme.usesTrackNumberColumn {
                Text("\(position)")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .italic()
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? LauncherTheme.raceWhite : (isDark ? Color.white.opacity(0.36) : Color.primary.opacity(0.36)))
                    .frame(width: 20, alignment: .center)
            }

            Image(nsImage: IconCache.shared.icon(for: item.url.path, iconFileName: item.iconFileName))
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: 28, height: 28)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(item.displayName)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(
                        isDark
                            ? Color.white.opacity(isSelected ? 0.98 : 0.90)
                            : Color.primary.opacity(isSelected ? 0.96 : 0.88)
                    )
                    .lineLimit(1)

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(
                            isDark
                                ? Color.white.opacity(isSelected ? 0.68 : 0.48)
                                : Color.primary.opacity(isSelected ? 0.62 : 0.48)
                        )
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                if theme.showsSectorBars {
                    sectorBars(isDark: isDark)
                } else if isRunning {
                    let dotColor: Color = if isSelected {
                        theme == .z4 ? LauncherTheme.lavaRed : theme.accentColor
                    } else {
                        isDark ? Color.white.opacity(0.50) : Color.primary.opacity(0.38)
                    }
                    Circle()
                        .fill(dotColor)
                        .frame(width: 5.5, height: 5.5)
                        .shadow(color: isSelected ? dotColor.opacity(0.85) : .clear, radius: 4)
                        .help(L10n.shared.runningTooltip)
                }

                if isSelected {
                    returnBadge
                } else if let shortcutNumber {
                    Text("⌘\(shortcutNumber)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(isDark ? Color.white.opacity(0.44) : Color.primary.opacity(0.38))
                }
            }
        }
        .padding(.horizontal, 11)
        .frame(height: LauncherLayout.rowHeight - LauncherLayout.rowSpacing)
        .background(rowHighlight(isDark: isDark))
        .contentShape(RoundedRectangle(cornerRadius: theme.rowCornerRadius, style: .continuous))
    }

    private func positionBadge(isDark: Bool) -> some View {
        let fg: Color = if isSelected {
            isDark ? LauncherTheme.carbonInk : LauncherTheme.raceWhite
        } else {
            isDark ? Color.white.opacity(0.82) : Color.primary.opacity(0.75)
        }
        let bg: Color = if isSelected {
            isDark ? LauncherTheme.raceWhite : LauncherTheme.carbonInk
        } else {
            isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.08)
        }

        return Text("P\(position)")
            .font(.system(size: 11.5, weight: .black, design: .monospaced))
            .monospacedDigit()
            .foregroundStyle(fg)
            .frame(minWidth: 30, minHeight: 22)
            .padding(.horizontal, 2)
            .background(
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .fill(bg)
            )
            .modifier(CenteredShear(slope: LauncherTheme.shearSlope))
            .fixedSize()
    }

    private func sectorBars(isDark: Bool) -> some View {
        let off = isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.12)
        return HStack(spacing: 2.5) {
            RoundedRectangle(cornerRadius: 1, style: .continuous)
                .fill(position == 1 ? LauncherTheme.sectorPurple : LauncherTheme.sectorGreen)
                .frame(width: 9, height: 4)
            RoundedRectangle(cornerRadius: 1, style: .continuous)
                .fill(isRunning ? LauncherTheme.sectorGreen : off)
                .frame(width: 9, height: 4)
            RoundedRectangle(cornerRadius: 1, style: .continuous)
                .fill(isSelected ? LauncherTheme.lavaRed : off)
                .frame(width: 9, height: 4)
        }
    }

    private var returnBadge: some View {
        let bg: Color = switch theme {
        case .z2x3, .z2: LauncherTheme.lavaRed
        case .z1: LauncherTheme.bladeBlue
        case .z3, .z4: Color.white.opacity(colorScheme == .dark ? 0.22 : 0.72)
        }
        let fg: Color = switch theme {
        case .z2x3, .z2, .z1: LauncherTheme.raceWhite
        case .z3, .z4: colorScheme == .dark ? LauncherTheme.raceWhite : LauncherTheme.carbonInk
        }

        return Image(systemName: "return")
            .font(.system(size: 10.5, weight: .bold))
            .foregroundStyle(fg)
            .padding(.horizontal, 6.5)
            .padding(.vertical, 3.5)
            .background(
                RoundedRectangle(cornerRadius: 4.5, style: .continuous)
                    .fill(bg)
            )
    }

    @ViewBuilder
    private func rowHighlight(isDark: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: theme.rowCornerRadius, style: .continuous)
        if isSelected {
            switch theme {
            case .z2x3, .z2:
                ZStack(alignment: .leading) {
                    shape.fill(
                        LinearGradient(
                            colors: isDark
                                ? [LauncherTheme.lavaRed.opacity(0.28), Color.white.opacity(0.11)]
                                : [LauncherTheme.lavaRed.opacity(0.18), Color.black.opacity(0.04)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    Rectangle()
                        .fill(LauncherTheme.lavaRed)
                        .frame(width: 3)
                }
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(
                        isDark ? Color.white.opacity(0.18) : LauncherTheme.lavaRed.opacity(0.32),
                        lineWidth: 0.5
                    )
                )
            case .z1:
                ZStack(alignment: .leading) {
                    shape.fill(
                        LinearGradient(
                            colors: isDark
                                ? [LauncherTheme.bladeBlue.opacity(0.28), Color.white.opacity(0.10)]
                                : [LauncherTheme.bladeBlue.opacity(0.18), Color.black.opacity(0.03)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    Rectangle()
                        .fill(LauncherTheme.bladeBlue)
                        .frame(width: 3)
                }
                .clipShape(shape)
                .overlay(
                    shape.strokeBorder(
                        LauncherTheme.bladeLightBlue.opacity(isDark ? 0.38 : 0.45),
                        lineWidth: 0.5
                    )
                )
            case .z3:
                shape
                    .fill(isDark ? Color.white.opacity(0.16) : Color.black.opacity(0.08))
                    .overlay(
                        shape.strokeBorder(
                            isDark ? Color.white.opacity(0.26) : Color.black.opacity(0.12),
                            lineWidth: 0.5
                        )
                    )
            case .z4:
                shape
                    .fill(
                        LinearGradient(
                            colors: isDark
                                ? [Color.white.opacity(0.24), Color.white.opacity(0.14)]
                                : [Color.black.opacity(0.10), Color.black.opacity(0.06)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay(
                        shape.strokeBorder(
                            LinearGradient(
                                colors: isDark
                                    ? [Color.white.opacity(0.38), Color.white.opacity(0.14)]
                                    : [Color.white.opacity(0.65), Color.black.opacity(0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 0.5
                        )
                    )
            }
        } else if isHovered {
            shape.fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.045))
        } else {
            Color.clear
        }
    }
}
