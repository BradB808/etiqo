import SwiftUI

struct BadgesView: View {
    @Environment(ProgressStore.self) private var progress
    @State private var selected: Badge?

    private var earnedCount: Int { Badge.all.filter { progress.hasBadge($0.id) }.count }

    private let columns = [
        GridItem(.flexible(), spacing: CU.S.sm),
        GridItem(.flexible(), spacing: CU.S.sm),
        GridItem(.flexible(), spacing: CU.S.sm),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: CU.S.lg) {
                summary

                ForEach(Badge.Family.allCases, id: \.self) { family in
                    let list = Badge.family(family)
                    VStack(alignment: .leading, spacing: CU.S.sm) {
                        SectionHeader(
                            title: family.rawValue,
                            subtitle: "\(list.filter { progress.hasBadge($0.id) }.count) of \(list.count)"
                        )
                        LazyVGrid(columns: columns, spacing: CU.S.md) {
                            ForEach(list) { badge in
                                Button {
                                    Haptics.tap()
                                    selected = badge
                                } label: {
                                    BadgeTile(badge: badge,
                                              earned: progress.hasBadge(badge.id),
                                              progress: badge.progress(progress))
                                }
                                .cuPressable()
                            }
                        }
                    }
                    .cuGutter()
                }

                Color.clear.frame(height: 16)
            }
            .padding(.top, CU.S.xs)
        }
        .background(CU.C.surface0)
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $selected) { badge in
            BadgeDetailSheet(badge: badge,
                             earned: progress.hasBadge(badge.id),
                             earnedAt: progress.data.badges[badge.id],
                             progressValue: badge.progress(progress))
            .presentationDetents([.height(400)])
            .presentationDragIndicator(.visible)
        }
    }

    private var summary: some View {
        VStack(spacing: CU.S.sm) {
            HStack(spacing: CU.S.md) {
                ZStack {
                    ProgressRing(progress: Double(earnedCount) / Double(max(1, Badge.all.count)),
                                 size: 58, lineWidth: 6, tint: CU.C.brand)
                    Text("\(earnedCount)").font(.cuStat(20)).foregroundStyle(CU.C.text)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(earnedCount) of \(Badge.all.count) earned")
                        .font(.cuSubhead).foregroundStyle(CU.C.text)
                    Text("Every badge is earned by travelling further or knowing more, none of them are bought.")
                        .font(.cuCaption).foregroundStyle(CU.C.textSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: CU.S.xs) {
                ForEach(Badge.Rarity.allCases, id: \.self) { r in
                    HStack(spacing: 4) {
                        Circle().fill(r.tint).frame(width: 7, height: 7)
                        Text(r.label).font(.cuMicro).foregroundStyle(CU.C.textFaint)
                    }
                    if r != .legendary { Spacer(minLength: 0) }
                }
            }
        }
        .padding(CU.S.md)
        .cuCard()
        .cuGutter()
    }
}

// MARK: - Tile

struct BadgeTile: View {
    let badge: Badge
    let earned: Bool
    let progress: Double

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(earned ? badge.rarity.tint.opacity(0.16) : CU.C.surface2)
                    .frame(width: 62, height: 62)

                if !earned {
                    Circle()
                        .trim(from: 0, to: max(0.001, progress))
                        .stroke(CU.C.brand.opacity(0.55), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 62, height: 62)
                }

                Image(systemName: badge.symbol)
                    .font(.system(size: 23, weight: .semibold))
                    .foregroundStyle(earned ? badge.rarity.tint : CU.C.textFaint.opacity(0.55))
            }
            .overlay(alignment: .bottomTrailing) {
                if earned {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(CU.C.jade)
                        .background(Circle().fill(CU.C.surface1).frame(width: 13, height: 13))
                        .offset(x: 2, y: 0)
                }
            }

            Text(badge.title)
                .font(.cuMicro)
                .foregroundStyle(earned ? CU.C.text : CU.C.textFaint)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(height: 26, alignment: .top)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(earned
            ? "\(badge.title), earned, \(badge.rarity.label)"
            : "\(badge.title), locked, \(Int(progress * 100)) percent complete. \(badge.detail)")
    }
}

// MARK: - Detail

struct BadgeDetailSheet: View {
    let badge: Badge
    let earned: Bool
    let earnedAt: Date?
    let progressValue: Double

    var body: some View {
        VStack(spacing: CU.S.md) {
            ZStack {
                Circle()
                    .fill(earned
                          ? AnyShapeStyle(RadialGradient(colors: [badge.rarity.tint.opacity(0.35), .clear], center: .center, startRadius: 2, endRadius: 70))
                          : AnyShapeStyle(Color.clear))
                    .frame(width: 130, height: 130)
                Circle()
                    .fill(earned ? badge.rarity.tint.opacity(0.16) : CU.C.surface2)
                    .frame(width: 96, height: 96)
                Image(systemName: badge.symbol)
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(earned ? badge.rarity.tint : CU.C.textFaint.opacity(0.6))
            }
            .padding(.top, CU.S.lg)

            VStack(spacing: 6) {
                Text(badge.title).font(.cuTitle).foregroundStyle(CU.C.text)
                Chip(text: badge.rarity.label.uppercased(), tint: badge.rarity.tint,
                     background: badge.rarity.tint.opacity(0.14))
                Text(badge.detail)
                    .font(.cuBody).foregroundStyle(CU.C.textSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if earned {
                if let earnedAt {
                    Text("Earned \(earnedAt.formatted(date: .abbreviated, time: .omitted))")
                        .font(.cuCaption).foregroundStyle(CU.C.jade)
                }
            } else {
                VStack(spacing: 6) {
                    XPBar(progress: progressValue, height: 8)
                        .frame(maxWidth: 220)
                    Text("\(Int(progressValue * 100))% of the way there")
                        .font(.cuCaption).foregroundStyle(CU.C.textFaint)
                }
            }

            Spacer(minLength: 0)
        }
        .cuGutter()
        .frame(maxWidth: .infinity)
        .background(CU.C.surface0)
    }
}
