import SwiftUI

struct HomeCounters: View {
  @EnvironmentObject var model: AppModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var openWardrobe: () -> Void
  var openCollection: (String) -> Void
  var openNews: () -> Void
  var body: some View {
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 10) { avatar; Spacer(minLength: 0); counters }
      VStack(spacing: 12) {
        HStack { avatar; Spacer(minLength: 0) }
        ViewThatFits(in: .horizontal) {
          counters
          VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) { newsButton; fireCounter }
            starsCounter
          }
        }.frame(maxWidth: .infinity, alignment: .trailing)
      }
    }
  }
  private var avatar: some View {
    Button(action: openWardrobe) {
      PlayerAvatar(userID: model.session?.user_id, size: 58)
        .overlay(alignment: .bottomTrailing) {
          Image(systemName: "tshirt.fill").font(.caption).padding(5).background(.regularMaterial, in: Circle()).offset(x: 8, y: 8)
        }.padding(.trailing, 8).padding(.bottom, 8)
    }.buttonStyle(.plain).accessibilityLabel("Bytt tilbehør").accessibilityIdentifier("avatar-picker")
  }
  private var counters: some View {
    HStack(spacing: 8) { newsButton; fireCounter; starsCounter }.fixedSize(horizontal: true, vertical: false)
  }
  private var fireCounter: some View {
    counter("fire", value: model.ownStreak?.current ?? 0, symbol: "flame.fill", color: SabboStyle.orange, label: "dager på rad", flame: flame)
  }
  private var starsCounter: some View {
    counter("stars", value: model.ownProgress?.stars.total ?? 0, symbol: "star.fill", color: .yellow, label: "stjerner")
  }
  private var newsButton: some View {
    Button(action: openNews) {
      Image(systemName: "newspaper").font(.title3.bold()).frame(minWidth: 44, minHeight: 48)
        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
        .overlay(alignment: .topTrailing) {
          if model.local.unreadNewsCount > 0 {
            Text(model.local.unreadNewsCount > 99 ? "99+" : "\(model.local.unreadNewsCount)")
              .font(.caption2.bold()).foregroundStyle(.white)
              .padding(.horizontal, 5).frame(minWidth: 20, minHeight: 20)
              .background(.red, in: Capsule()).offset(x: 3, y: -3)
              .accessibilityHidden(true)
          }
        }
    }.buttonStyle(.plain).accessibilityLabel("Nyheter")
      .accessibilityValue(model.local.unreadNewsCount == 0 ? "Ingen uleste nyheter" : model.local.unreadNewsCount == 1 ? "1 ulest nyhet" : "\(model.local.unreadNewsCount) uleste nyheter")
      .accessibilityIdentifier("home-news")
  }
  /// The flame is dim until today's session is delivered and wiggles from 18:00 while a streak is at risk.
  private var flame: FlameState {
    guard let streak = model.ownStreak else { return .none }
    if streak.exam_goal?.phase == "frozen" { return .none }
    if streak.completed_today || (streak.exam_goal?.phase != "active" && model.hasSubmitted) { return .lit }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = StudyText.oslo
    return streak.current > 0 && calendar.component(.hour, from: model.bonusNow) >= 18 ? .atRisk : .waiting
  }
  private func counter(_ id: String, value: Int, symbol: String, color: Color, label: String, flame: FlameState = .none) -> some View {
    CounterChip(value: value, symbol: symbol, color: color, stars: id == "stars", flame: flame) { openCollection(id) }
      .accessibilityLabel("\(value) \(label)")
      .accessibilityValue(flame == .atRisk ? "Lever i dag for å holde streaken" : flame == .lit ? "Levert i dag" : "")
      .accessibilityHint(id == "stars" ? "Vis stjernegaver og achievements" : "Vis streak og belønningene")
      .accessibilityIdentifier("home-counter-" + id)
  }
}

enum FlameState { case none, waiting, atRisk, lit }

private struct CounterChip: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  let value: Int
  let symbol: String
  let color: Color
  let stars: Bool
  var flame: FlameState = .none
  var action: () -> Void
  @State private var gathering = false
  @State private var arrived = false
  @State private var animationID = UUID()
  var body: some View {
    Button(action: action) {
      HStack(spacing: 6) {
        Image(systemName: symbol).foregroundStyle(color)
          .opacity(flame == .waiting || flame == .atRisk ? 0.55 : 1)
          .symbolEffect(.bounce, value: reduceMotion ? 0 : value)
          .symbolEffect(.breathe, isActive: flame == .lit && !reduceMotion && SabboFX.continuousMotion)
          .symbolEffect(.wiggle, isActive: flame == .atRisk && !reduceMotion && SabboFX.continuousMotion)
        Text("\(value)").foregroundStyle(.primary).contentTransition(.numericText())
      }.font(.system(.title3, design: .rounded, weight: .heavy))
        .padding(.horizontal, 14).padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
        .overlay {
          if gathering {
            ForEach(0..<4) { index in
              Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow)
                .offset(x: arrived ? 0 : CGFloat(index - 2) * 16, y: arrived ? 0 : 52 + CGFloat(index % 2) * 12)
                .opacity(arrived ? 0 : 1).scaleEffect(arrived ? 0.4 : 1)
            }.accessibilityHidden(true)
          }
        }
    }.buttonStyle(.plain)
      .animation(reduceMotion ? nil : .spring(duration: 0.45), value: value)
      .onChange(of: value) { old, new in
        guard stars, new > old, !reduceMotion else { return }
        let id = UUID(); animationID = id; arrived = false; gathering = true
        Task {
          try? await Task.sleep(for: .milliseconds(30))
          guard animationID == id else { return }
          withAnimation(.easeOut(duration: 0.8)) { arrived = true }
          try? await Task.sleep(for: .milliseconds(850))
          if animationID == id { gathering = false }
        }
      }
  }
}

struct AchievementRow: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  let achievement: Achievement
  var compact = false
  var body: some View {
    Group {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: 14) {
          HStack { icon; Spacer(minLength: 12); stars }
          details
        }
      } else {
        HStack(alignment: .center, spacing: 14) {
          icon
          details
          Spacer(minLength: 0)
          stars
        }
      }
    }.accessibilityElement(children: .combine)
  }
  private var icon: some View {
    Image(systemName: achievement.earned ? "checkmark.seal.fill" : achievement.symbol)
      .font(.title2).foregroundStyle(achievement.earned ? Color("AccentColor") : .secondary)
      .padding(12).background(SabboStyle.mint.opacity(0.4), in: RoundedRectangle(cornerRadius: 15))
      .accessibilityHidden(true)
  }
  private var details: some View {
    VStack(alignment: .leading, spacing: 5) {
      Text(achievement.title).font(.system(.headline, design: .rounded)).foregroundStyle(.primary)
      if !compact { Text(achievement.description).font(.subheadline).foregroundStyle(.secondary) }
      Text(achievement.earned ? "Låst opp" : "\(achievement.progress)/\(achievement.target)")
        .font(.caption.bold()).foregroundStyle(.secondary)
    }.frame(maxWidth: .infinity, alignment: .leading).fixedSize(horizontal: false, vertical: true)
  }
  private var stars: some View {
    Label("+\(achievement.stars)", systemImage: "star.fill")
      .font(.subheadline.bold()).foregroundStyle(.primary).fixedSize()
  }
}

struct AchievementPreview: View {
  @EnvironmentObject var model: AppModel
  var open: () -> Void
  private var next: Achievement? {
    model.ownProgress?.achievements?.filter { !$0.earned }.sorted {
      Double($0.progress) / Double($0.target) > Double($1.progress) / Double($1.target)
    }.first
  }
  var body: some View {
    if let next {
      Button(action: open) { AchievementRow(achievement: next, compact: true).padding(16) }
        .buttonStyle(.plain).background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
        .accessibilityIdentifier("achievement-preview")
    }
  }
}

struct RewardCollection: View {
  @EnvironmentObject var model: AppModel
  @Environment(\.dismiss) private var dismiss
  let stars: Bool
  @State private var showLearner = false
  private var peer: PersonProgress? { model.learnerProgressForOwner }
  private var viewingPeer: Bool { showLearner && peer != nil }
  private var progress: PersonProgress? { viewingPeer ? peer : model.ownProgress }
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 24) {
        if stars {
          if let peer {
            Picker("Person", selection: $showLearner) {
              Text("Meg").tag(false)
              Text(peer.streak.name).tag(true)
            }.pickerStyle(.segmented).accessibilityIdentifier("achievement-person")
          }
          Label("\(progress?.stars.total ?? 0) stjerner", systemImage: "star.fill")
            .font(.system(.largeTitle, design: .rounded, weight: .heavy))
          if !viewingPeer {
            if let next = StreakReward.starMilestones.first(where: { $0.threshold > (model.ownProgress?.stars.total ?? 0) }) {
              Text("\(next.threshold - (model.ownProgress?.stars.total ?? 0)) stjerner til neste gave").foregroundStyle(.secondary)
            }
            HStack {
              ForEach(StreakReward.starMilestones) { reward in
                NavigationLink {
                  let presentation = reward.presentation(userID: model.session?.user_id, best: model.rewardValue(reward))
                  StreakRewardView(presentation: presentation).onAppear { model.rewardShown(presentation) }
                } label: {
                  VStack(spacing: 8) {
                    RewardIcon(reward: reward, unlocked: model.rewardValue(reward) >= reward.threshold, size: 56)
                    Text("\(reward.threshold) ★").font(.headline).foregroundStyle(.primary)
                  }.frame(maxWidth: .infinity).padding(.vertical, 12)
                }.buttonStyle(.plain).accessibilityIdentifier("stars-reward-\(reward.threshold)")
                  .accessibilityLabel("Stjernegave, \(reward.threshold) stjerner")
              }
            }
          }
          if viewingPeer {
            NavigationLink {
              LearnerPracticeHistory()
            } label: {
              Label("Øvingssvar", systemImage: "list.clipboard")
            }
          }
          Label(viewingPeer ? "\(peer?.streak.name ?? "") sine achievements" : "Achievements", systemImage: "trophy.fill")
            .font(.system(.title2, design: .rounded, weight: .bold))
          ForEach(progress?.achievements ?? []) { item in
            AchievementRow(achievement: item).padding(16)
              .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
          }
          Text("Karakteren gir 1–6 stjerner. Nye kosmetiske gjenstander gir én ekstra stjerne. Hver achievement viser sin egen engangsbelønning og hva som kreves.")
            .font(.footnote).foregroundStyle(.secondary)
        } else {
          ProgressPanel()
          Text("Lever dagsøkten før midnatt for å holde streaken. Opptjente kister beholdes ved en pause.")
            .font(.subheadline).foregroundStyle(.secondary)
        }
      }.padding(22).frame(maxWidth: 620).frame(maxWidth: .infinity)
    }.accessibilityIdentifier("reward-collection")
      .background(Color(.systemGroupedBackground)).navigationTitle(stars ? "Stjerner og achievements" : "Streak")
      .navigationBarTitleDisplayMode(.inline)
      .onChange(of: model.session?.user_id) { _, _ in showLearner = false }
      .task { await model.refreshProgress() }
      .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Ferdig") { dismiss() } } }
  }
}
