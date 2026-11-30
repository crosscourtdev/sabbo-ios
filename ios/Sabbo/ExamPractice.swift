import SwiftUI
import AVFAudio

private struct ExamRound: Decodable {
  struct Card: Decodable {
    let id: String
    let question: Question
    let deadline: Double
    let answer: String
  }
  struct Feedback: Decodable, Identifiable {
    let id, title, prompt, answer, status: String
    let dance_version: Int?
    let result: GradeResult?
    let review_question: Question?
  }
  struct Milestone: Decodable {
    let id: String
    let threshold, stars, run: Int
    let earned: Bool
  }
  let title: String
  let oral: Bool
  let card: Card?
  let history, previous_history: [Feedback]
  let milestones: [Milestone]
  let available, conflict: Bool
  let practiced, total: Int
}

struct ExamPractice: View {
  let canCelebrate: Bool
  @State private var celebration: RewardCelebration?
  @EnvironmentObject var model: AppModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @StateObject private var speech = OralPractice()
  @State private var preparing = false
  @State private var round: ExamRound?
  @State private var answer = ""
  @State private var busy = false
  @State private var message: String?
  @State private var confirmSkip = false
  @State private var micTest = false

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        if let round {
          if let card = round.card {
            if round.oral && !OralPractice.isPhone {
              Text("Åpne Øving på iPhone for å svare muntlig.")
            } else { writing(card, oral: round.oral) }
          } else {
            practiceSummary(round)
          }
        } else if message == nil { ProgressView() }
        if preparing && round?.card == nil { ProgressView("Gjør mikrofonen klar") }
        if round?.card == nil, let notice = speech.notice { Text(notice).foregroundStyle(.secondary) }
        if let message {
          Text(message).foregroundStyle(.secondary)
          Button("Oppdater") { Task { await update() } }.disabled(busy)
        }
      }.padding(20).frame(maxWidth: 680, alignment: .leading).frame(maxWidth: .infinity)
    }
      .background(Color(.systemGroupedBackground))
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if let round, round.oral, let card = round.card, OralPractice.isPhone {
          TimelineView(.periodic(from: .now, by: 1)) { tick in
            oralControls(card, canRecord: tick.date.timeIntervalSince1970 < card.deadline)
          }
          .padding(.horizontal, 20).padding(.vertical, 10)
          .frame(maxWidth: .infinity)
          .background(.regularMaterial)
        }
      }
      .sheet(isPresented: $micTest) { SpeechCheckView() }
      .navigationTitle("Øving")
      .toolbar {
        if let round, round.oral, round.card == nil {
          ToolbarItem(placement: .primaryAction) {
            NavigationLink {
              List {
                Text("\(round.practiced) av \(round.total) oppgaver øvd").foregroundStyle(.secondary)
                ForEach(round.history + round.previous_history) { item in
                  DisclosureGroup(item.title) { review(item) }
                }
              }.navigationTitle("Historikk")
            } label: { Label("Historikk", systemImage: "clock.arrow.circlepath") }
          }
        }
        if round?.card != nil && (round?.oral != true || OralPractice.isPhone) {
          ToolbarItem(placement: .primaryAction) {
            Menu {
              Button("Avbryt oppgaven", role: .destructive) { confirmSkip = true }
            } label: { Label("Valg for oppgaven", systemImage: "ellipsis.circle") }
            .disabled(busy)
          }
        }
      }
      .fullScreenCover(item: $celebration) { value in
        RewardCelebrationView(celebration: value).presentationBackground(.clear)
      }
      .onChange(of: model.celebrationScope) { _, _ in celebration = nil }
      .task(id: celebrationTrigger) {
        guard canCelebrate, let round, round.card == nil, celebration == nil else { return }
        let ids = Set(round.milestones.filter(\.earned).map(\.id))
        let recorded = model.ownProgress?.achievements?.filter(\.earned).map(\.id) ?? []
        guard !ids.isEmpty, ids.isSubset(of: recorded) else { return }
        let notices = model.pendingRewardNotices().filter { notice in
          if case .achievement(let achievement) = notice.content { return ids.contains(achievement.id) }
          return false
        }
        if !notices.isEmpty {
          celebration = RewardCelebration(scope: model.celebrationScope, notices: notices)
        }
      }
      .confirmationDialog("Avbryte oppgaven og bryte rekken?", isPresented: $confirmSkip) {
        Button("Avbryt oppgaven", role: .destructive) { Task { await update("skip") } }
      }
      .onDisappear { speech.stop() }
      .onChange(of: scenePhase) { _, phase in
        if phase == .background { speech.stop() }
        if phase == .active && round?.card == nil { Task { await update() } }
      }
      .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.interruptionNotification)) { note in
        if note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue {
          speech.stop()
        }
      }
      .task {
        #if DEBUG
        if model.testing && ProcessInfo.processInfo.environment["SABBO_SPEECH_CHECK_FIXTURE"] == "1" {
          round = ExamRound(title: "Muntlig", oral: true, card: nil, history: [], previous_history: [],
                            milestones: [], available: true, conflict: false, practiced: 0, total: 3)
          return
        }
        if model.testing && ProcessInfo.processInfo.environment["SABBO_ORAL_LAYOUT_FIXTURE"] == "1" {
          let question = Question(id: "oral-layout", version: 1, subject_id: "sample", goal_ids: [],
            prompt: "Hva er kildene uenige om?",
            materials: [QuestionMaterial(title: "To utdrag", body: String(repeating: "En kilde begrunner svaret med et eksempel. ", count: 45), attribution: "Eksempelsamlingen")],
            expectations: ["Vurder argumentene"])
          round = ExamRound(title: "Muntlig", oral: true,
            card: .init(id: "layout", question: question, deadline: Date().addingTimeInterval(300).timeIntervalSince1970, answer: ""),
            history: [], previous_history: [], milestones: [], available: false, conflict: false, practiced: 0, total: 1)
          return
        }
        #endif
        await update()
        var ticks = 0
        while !Task.isCancelled {
          do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
          ticks += 1
          if let card = round?.card {
            if round?.oral == true {
              if Date().timeIntervalSince1970 >= card.deadline { speech.stop() }
            } else if Date().timeIntervalSince1970 >= card.deadline {
              await update("submit")
            } else if card.answer != answer {
              await update("draft")
            }
          } else if ticks.isMultiple(of: 6), round?.history.contains(where: { ["processing","queued"].contains($0.status) }) == true {
            await update()
          }
        }
      }
  }

  private var celebrationTrigger: [String] {
    guard canCelebrate, celebration == nil, let round, round.card == nil else { return [] }
    let earned = model.ownProgress?.achievements?.filter(\.earned).map(\.id) ?? []
    return [model.celebrationScope] + round.milestones.filter(\.earned).map(\.id) + earned
  }

  private func writing(_ card: ExamRound.Card, oral: Bool) -> some View {
    TimelineView(.periodic(from: .now, by: 1)) { timeline in
      let seconds = max(0, Int(ceil(card.deadline - timeline.date.timeIntervalSince1970)))
      VStack(alignment: .leading, spacing: 18) {
        HStack(alignment: .firstTextBaseline) {
          if !oral { Text(card.question.title ?? "Oppgave").font(.system(.title2, design: .rounded, weight: .bold)) }
          else { Text("Muntlig").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary) }
          Spacer(minLength: 12)
          Label(String(format: "%d:%02d", seconds / 60, seconds % 60), systemImage: "timer")
            .font(.headline.monospacedDigit()).fixedSize()
            .accessibilityLabel("Tid igjen: \(seconds) sekunder")
        }
        if oral {
          Text(card.question.displayPrompt).font(.system(.title2, design: .rounded, weight: .semibold))
            .fixedSize(horizontal: false, vertical: true)
          QuestionMaterials(question: card.question, showExpectations: false)
          if !speech.takes.isEmpty {
            Divider()
            if speech.takes.count > 1 {
              Picker("Velg opptak", selection: $speech.selected) {
                ForEach(speech.takes.indices, id: \.self) { i in Text("Opptak \(i + 1)").tag(i) }
              }.disabled(speech.phase != .idle || busy || preparing)
            } else { Text("Ditt svar").font(.headline) }
            Text(speech.takes[speech.selected]).frame(maxWidth: .infinity, alignment: .leading)
          }
        } else {
          QuestionPrompt(question: card.question)
          QuestionMaterials(question: card.question)
          AnswerEditor(text: Binding(get: { answer }, set: {
            answer = String($0.prefix(6000))
            UserDefaults.standard.set(["id": card.id, "base": card.answer, "answer": answer], forKey: draftKey)
          }), blocked: { message = "Skriv svaret med egne ord." })
            .frame(minHeight: 230).disabled(seconds == 0)
            .accessibilityLabel("Ditt svar")
          Button("Lever svar") { Task { await update("submit") } }.buttonStyle(PlayButton())
            .disabled(busy || seconds == 0 || answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
    }
  }

  private func oralControls(_ card: ExamRound.Card, canRecord: Bool) -> some View {
    VStack(spacing: 8) {
      if let notice = speech.notice { Text(notice).font(.footnote).foregroundStyle(.secondary) }
      switch speech.phase {
      case .recording:
        Button { speech.stop() } label: {
          HStack(spacing: 10) {
            Label("Stopp opptak", systemImage: "stop.fill")
            TimelineView(.periodic(from: .now, by: 0.12)) { _ in
              let level = speech.microphoneLevel()
              HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<6) { i in
                  Capsule().fill(SabboStyle.forest.opacity(Double(i) < level * 6 ? 1 : 0.20))
                    .frame(width: 3, height: CGFloat(5 + i * 2))
                }
              }
            }.accessibilityHidden(true)
          }
        }.buttonStyle(PlayButton())
      case .transcribing:
        ProgressView("Gjør om tale til tekst").frame(minHeight: 52)
      case .idle:
        if preparing {
          ProgressView("Gjør mikrofonen klar").frame(minHeight: 52)
        } else {
          if speech.pendingFile != nil {
            Button("Prøv transkribering på nytt") { beginCapture(card, retry: true) }
              .buttonStyle(.bordered).disabled(busy)
          }
          if !speech.takes.isEmpty {
            Button("Lever svar") { Task { await update("submit") } }
              .buttonStyle(PlayButton()).disabled(busy)
            if canRecord {
              HStack(spacing: 20) {
                Button("Fortsett svaret") { beginCapture(card, continuing: true) }
                Button("Ta på nytt") { beginCapture(card) }
              }.font(.subheadline.weight(.semibold)).frame(minHeight: 44).disabled(busy)
            }
          } else if canRecord {
            Button { beginCapture(card) } label: {
              Label(speech.pendingFile == nil ? "Ta opp svar" : "Ta på nytt", systemImage: "mic.fill")
            }.buttonStyle(PlayButton()).disabled(busy)
          } else {
            if speech.pendingFile == nil { Text("Tiden er ute. Ingen opptak å levere.").font(.subheadline) }
            Button("Avslutt oppgaven") { confirmSkip = true }
          }
        }
      }
    }.frame(maxWidth: 640)
  }

  private func beginCapture(_ card: ExamRound.Card, continuing: Bool = false, retry: Bool = false) {
    guard !preparing, !busy else { return }
    preparing = true
    Task {
      defer { preparing = false }
      guard await speech.prepare(), round?.card?.id == card.id, scenePhase == .active,
            model.selectedTab == "exam" else { return }
      if retry { speech.retryTranscription() }
      else { speech.record(until: Date(timeIntervalSince1970: card.deadline), continuing: continuing) }
    }
  }

  @ViewBuilder private func practiceSummary(_ round: ExamRound) -> some View {
    let last = round.history.first
    let pending = last.map { ["processing", "queued"].contains($0.status) } ?? false
    let failed = last.map { $0.status != "skipped" && $0.result == nil } == true && !pending
    if let last {
      if pending {
        VStack(spacing: 8) {
          PracticeWaitingScene(version: last.dance_version ?? 5, reduceMotion: reduceMotion)
            .frame(width: 124, height: 122).accessibilityHidden(true)
          Text("Sjekker svar").font(.headline)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
      }
      if !round.oral || !pending {
        VStack(alignment: .leading, spacing: 12) {
          if !round.oral {
            VStack(alignment: .leading, spacing: 4) {
              Text("PoMe").font(.subheadline.weight(.semibold)).foregroundStyle(Color.accentColor)
              Text(last.title).font(.system(.title2, design: .rounded, weight: .bold))
            }
          }
          if let grade = last.result?.grade {
            VStack(alignment: .leading, spacing: 2) {
              Text("Karakter").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
              Text(String(grade)).font(.system(.largeTitle, design: .rounded, weight: .bold))
            }
            .accessibilityElement(children: .combine)
            Divider()
          }

          if let result = last.result {
            Text(result.improvement.isEmpty ? result.reason : result.improvement)
            if !round.oral && result.grade != nil { streakProgress(round) }
          } else if failed {
            Button("Prøv vurderingen igjen") { Task { await update("retry") } }
              .buttonStyle(PlayButton()).disabled(busy)
          } else if !pending {
            Text(statusText(last)).font(.headline)
          }
          DisclosureGroup(round.oral ? "Se vurdering" : "Se gjennom svaret") { review(last, waiting: pending) }.id(last.id)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: pending)
      }
    } else {
      Text(round.oral ? "Religion · muntlig" : round.title).font(.system(.title2, design: .rounded, weight: .bold))
      Text(round.oral ? "5 minutter per oppgave" : "Fem minutter per oppgave. Oppgaver du strever med kommer tilbake oftere.")
        .foregroundStyle(.secondary)
      if !round.oral { streakProgress(round) }
    }
    if round.oral, let goal = model.ownStreak?.exam_goal, goal.phase == "active" {
      Label(goal.summary, systemImage: "flame").font(.subheadline).foregroundStyle(.secondary)
    }
    if !pending && !failed {
      if round.oral && !OralPractice.isPhone {
        Text("Åpne Øving på iPhone for å svare muntlig.").foregroundStyle(.secondary)
      } else if round.available {
        Button(model.ownStreak?.exam_goal?.phase == "active" && model.ownStreak?.exam_goal?.oral_count == 2 ? "Start siste øving" : (last == nil ? "Start øving" : "Neste oppgave")) { Task {
          guard !preparing else { return }
          preparing = true
          defer { preparing = false }
          if round.oral {
            guard await speech.prepare(), model.selectedTab == "exam", scenePhase == .active else { return }
          }
          await update("start")
        } }
          .buttonStyle(PlayButton()).disabled(busy || preparing)
      } else {
        Text("Ingen nye oppgaver akkurat nå.").foregroundStyle(.secondary)
      }
    }
    if round.oral && OralPractice.isPhone {
      Button { micTest = true } label: { Label("Test mikrofon", systemImage: "mic.badge.plus") }
        .disabled(preparing || busy)
    }
    if !round.oral {
      Text("\(round.practiced) av \(round.total) oppgaver øvd").font(.footnote).foregroundStyle(.secondary)
      let earlier = Array(round.history.dropFirst()) + round.previous_history
      if !earlier.isEmpty {
        DisclosureGroup("Tidligere svar") {
          ForEach(earlier) { item in
            DisclosureGroup(item.title) { review(item) }.padding(.vertical, 6)
          }
        }
      }
    }
  }

  @ViewBuilder private func streakProgress(_ round: ExamRound) -> some View {
    let target = round.milestones.filter { !$0.earned }.sorted {
      if $0.run != $1.run { return $0.run > $1.run }
      return $0.threshold < $1.threshold
    }.first
    if let target {
      VStack(alignment: .leading, spacing: 7) {
        HStack(spacing: 5) {
          ForEach(0..<3) { step in
            Capsule().fill(step < target.run ? SabboStyle.forest : Color.secondary.opacity(0.22))
              .frame(width: 28, height: 5)
          }
        }.accessibilityHidden(true)
        Text(target.run == 2
             ? "Én til med \(target.threshold) eller bedre gir \(target.stars) stjerner."
             : "\(target.run) av 3 oppgaver på rad med \(target.threshold) eller bedre")
          .font(.subheadline).foregroundStyle(.secondary)
      }
    }
  }

  private func statusText(_ item: ExamRound.Feedback) -> String {
    switch item.status {
    case "processing", "queued": return "Svaret vurderes …"
    case "skipped": return "Oppgaven er avbrutt."
    default: return "Vurdering er utilgjengelig."
    }
  }

  private func review(_ item: ExamRound.Feedback, waiting: Bool = false) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(item.prompt)
      Divider()
      Text("Ditt svar").font(.headline)
      Text(item.answer.isEmpty ? "Ingen tekst levert." : item.answer)
      if let result = item.result {
        if let grade = result.grade { Text("Karakter \(grade)").font(.headline) }
        if let question = item.review_question {
          Text(result.reason)
          if let criteria = question.rubric?.criteria {
            ForEach(criteria, id: \.id) { criterion in
              if let graded = result.criteria.first(where: { $0.id == criterion.id }) {
                CriterionFeedback(criterion: graded, part: question)
              } else { Text(criterion.expectation).font(.subheadline) }
            }
          }
          SourceLinks(question: question)
        } else { AssessmentSummary(result: result, showsCriteria: true) }
      } else if !waiting { Text(statusText(item)).foregroundStyle(.secondary) }
    }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 12)
  }

  private var draftKey: String { "exam-draft-\(model.session?.user_id ?? "")" }

  @MainActor private func update(_ action: String? = nil) async {
    guard !busy, let user = model.session?.user_id else { return }
    busy = true
    defer { busy = false }
    let previous = round?.card?.id
    do {
      let next: ExamRound
      if let action {
        let oral = round?.oral == true
        let submitted = oral && action == "submit" && speech.takes.indices.contains(speech.selected)
          ? speech.takes[speech.selected] : answer
        var body: [String: Any] = ["action": action, "answer": submitted,
                                   "input_mode": oral ? "iphone_speech" : "written"]
        if let base = round?.card?.answer { body["base_answer"] = base }
        if let id = previous ?? round?.history.first?.id { body["card_id"] = id }
        next = try await model.api.send("/exam/practice", body: body)
      } else {
        next = try await model.api.get("/exam/practice")
      }
      guard model.session?.user_id == user else { return }
      speech.bind(user: user, card: next.oral ? next.card?.id : nil)
      let draft = UserDefaults.standard.dictionary(forKey: draftKey) as? [String: String]
      if let card = next.card {
        if next.conflict {
          answer = card.answer
        } else if card.id != previous {
          let canRestore = draft?["id"] == card.id && draft?["base"] == card.answer
          answer = canRestore ? draft?["answer"] ?? card.answer : card.answer
        } else if action == nil && answer == round?.card?.answer {
          answer = card.answer
        }
        if card.answer == answer {
          UserDefaults.standard.removeObject(forKey: draftKey)
        } else {
          UserDefaults.standard.set(["id": card.id, "base": card.answer, "answer": answer], forKey: draftKey)
        }
      } else {
        answer = ""
        UserDefaults.standard.removeObject(forKey: draftKey)
      }
      let earned = next.milestones.filter(\.earned).map(\.threshold)
      let refreshRewards = !earned.isEmpty && earned != round?.milestones.filter(\.earned).map(\.threshold)
      round = next
      message = next.conflict ? "En annen enhet lagret svaret først. Det lagrede svaret vises her." : nil
      if refreshRewards || action == "submit" { await model.refreshProgress() }
    } catch {
      if !Task.isCancelled { message = "Kunne ikke synkronisere eksamensøkten." }
    }
  }
}

struct PracticeWaitingScene: View {
  let version: Int
  let reduceMotion: Bool

  var body: some View {
    PracticeDance(version: version)
      .transition(reduceMotion ? .identity : .asymmetric(insertion: .opacity, removal: .offset(y: -8).combined(with: .opacity)))
  }
}

private struct PracticeDance: UIViewRepresentable {
  let version: Int

  func makeUIView(context: Context) -> PracticeDanceImageView { PracticeDanceImageView() }
  func updateUIView(_ view: PracticeDanceImageView, context: Context) { view.show(version) }
}

final class PracticeDanceImageView: UIImageView {
  private var version: Int?
  private static let clips = [5: frames(named: "PracticeDance5"), 6: frames(named: "PracticeDance6")]

  private static func frames(named name: String) -> [UIImage] {
    guard let sheet = UIImage(named: name)?.cgImage else { return [] }
    let width = sheet.width / 4
    let height = sheet.height / 2
    return (0..<8).compactMap { index in
      let rect = CGRect(x: index % 4 * width, y: index / 4 * height, width: width, height: height)
      return sheet.cropping(to: rect).map { UIImage(cgImage: $0) }
    }
  }

  func show(_ version: Int) {
    guard version != self.version else { return }
    self.version = version
    stopAnimating()
    let frames = Self.clips[version] ?? Self.clips[5] ?? []
    contentMode = .scaleAspectFit
    isAccessibilityElement = true
    accessibilityLabel = "Svaret er levert og vurderes"
    image = frames.first
    animationImages = frames
    animationDuration = 0.8
    animationRepeatCount = 0
    if window != nil { startAnimating() }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window == nil { stopAnimating() }
    else if animationImages != nil { startAnimating() }
  }
}

private struct SpeechCheckView: View {
  @EnvironmentObject var model: AppModel
  @Environment(\.dismiss) private var dismiss
  @Environment(\.scenePhase) private var scenePhase
  @StateObject private var speech = OralPractice()
  @State private var busy = false
  @State private var visible = false
  @State private var error: String?

  var body: some View {
    NavigationStack {
      List {
        Section {
          switch speech.phase {
          case .idle:
            Button(speech.takes.isEmpty ? "Ta opp en setning" : "Ta opp på nytt") {
              Task {
                busy = true
                defer { busy = false }
                if await speech.prepare(), visible, scenePhase == .active {
                  speech.record(until: Date().addingTimeInterval(15))
                }
              }
            }.disabled(busy)
          case .recording:
            Button("Stopp opptaket") { speech.stop() }
          case .transcribing:
            ProgressView("Gjør opptaket om til tekst")
          }
        } footer: { Text("Si en kort setning på norsk. Bare bekreftelsen deles.") }
        if let notice = speech.notice {
          Section {
            Text(notice)
            if let url = URL(string: UIApplication.openSettingsURLString) {
              Link("Åpne Innstillinger", destination: url)
            }
          }
        }
        if let text = speech.takes.last, speech.phase == .idle {
          Section("Ble dette riktig?") {
            Text(text)
            Button("Ja, teksten stemmer") {
              Task {
                busy = true
                defer { busy = false }
                do {
                  let _: [String: Bool] = try await model.api.send("/exam/practice/speech-check", body: [:])
                  await model.refreshProgress()
                  dismiss()
                } catch { self.error = "Kunne ikke lagre bekreftelsen. Prøv igjen." }
              }
            }.disabled(busy)
          }
        }
        if let error { Text(error) }
      }
      .navigationTitle("Test mikrofon")
      .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Lukk") { dismiss() } } }
    }
    .onAppear { visible = true; speech.beginTest() }
    .onDisappear { visible = false; speech.endTest() }
    .onChange(of: scenePhase) { _, phase in if phase == .background { speech.stop() } }
  }
}
