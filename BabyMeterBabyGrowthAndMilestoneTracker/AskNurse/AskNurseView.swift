import SwiftUI
import SwiftData

struct AskNurseView: View {
    @Bindable var baby: Baby
    @Environment(\.modelContext) private var modelContext
    @State private var draft: String
    @State private var submittedQuestion = ""
    @State private var phase: Phase = .empty
    @State private var response: GuidanceResponse?
    @State private var included = Set(ContextCategory.allCases)
    @State private var saved = false
    @State private var feedback: Bool?
    private let guidance: any GuidanceProviding
    private let contextProvider: any BabyContextProviding
    private let timelineWriter: @MainActor (ModelContext) -> any TimelineWriting
    private let analytics: any AnalyticsTracking

    enum Phase { case empty, composing, loading, answer, unsupported, urgent, missingContext, failure }
    init(
        baby: Baby,
        initialQuestion: String = "",
        guidance: any GuidanceProviding = LocalGuidanceProvider(),
        contextProvider: any BabyContextProviding = LocalBabyContextProvider(),
        timelineWriter: @escaping @MainActor (ModelContext) -> any TimelineWriting = { LocalTimelineWriter(context: $0) },
        analytics: any AnalyticsTracking = LocalAnalyticsTracker()
    ) {
        self.baby = baby; _draft = State(initialValue: initialQuestion)
        self.guidance = guidance; self.contextProvider = contextProvider
        self.timelineWriter = timelineWriter; self.analytics = analytics
        _phase = State(initialValue: initialQuestion.isEmpty ? .empty : .composing)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView { VStack(alignment: .leading, spacing: 16) {
                intro; contextChips
                if phase == .loading { ProgressView("ask.loading").frame(maxWidth: .infinity).padding() }
                if let response { answerCard(response) }
                if phase == .failure { failureCard }
                if response == nil && phase != .loading { examples }
                history
            }.padding() }
            disclaimer
            inputBar
        }
        .background(BMColor.background)
        .navigationTitle("ask.title").navigationBarTitleDisplayMode(.inline)
        .onAppear { analytics.track("ask_opened", properties: [:]) }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("ask.heading", systemImage: "stethoscope").font(.bmHeading(22)).foregroundStyle(baby.theme.accentColor)
            Text("ask.intro").font(.bmBody(14)).foregroundStyle(BMColor.textSecondary)
        }.padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card))
    }
    private var contextChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ask.context.heading").font(.bmBodyMedium(13))
            ScrollView(.horizontal, showsIndicators: false) { HStack {
                ForEach(ContextCategory.allCases) { category in if included.contains(category) {
                    Button { included.remove(category) } label: { Label(category.title, systemImage: "xmark").font(.bmBody(12)).padding(8).background(baby.theme.accentColor.opacity(0.12), in: Capsule()) }
                    .accessibilityLabel(UserFacingLabel.resolve("ask.context.remove.\(category.rawValue)", fallback: "Remove \(category.title) context", context: category.title))
                } }
            } }
            if included.count < ContextCategory.allCases.count { Button("ask.context.restore") { included = Set(ContextCategory.allCases) }.font(.bmBody(12)) }
        }
    }
    private var examples: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ask.examples").font(.bmBodyMedium(14))
            ForEach(["Should my baby be crawling yet?", "How can I encourage first words?", "What can I notice during tummy time?"], id: \.self) { item in
                Button(item) { draft = item; phase = .composing }.buttonStyle(.bordered).tint(baby.theme.accentColor)
            }
        }
    }
    private func section(_ heading: LocalizedStringKey, _ text: String?) -> some View {
        Group { if let text, !text.isEmpty { VStack(alignment: .leading, spacing: 4) { Text(heading).font(.bmBodyMedium(14)); Text(text).font(.bmBody(14)) } } }
    }
    private func answerCard(_ item: GuidanceResponse) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            section("ask.section.short", item.shortAnswer)
            section("ask.section.why", item.whyItMayFit)
            section("ask.section.notice", item.whatToNotice)
            section("ask.section.try", item.whatToTry)
            section("ask.section.contact", item.whenToContactProfessional)
            if let source = item.source { VStack(alignment: .leading, spacing: 4) { Text("ask.section.source").font(.bmBodyMedium(14)); Text(source).font(.caption).foregroundStyle(BMColor.textSecondary) } }
            Divider()
            Text("ask.was_helpful").font(.bmBodyMedium(13))
            HStack {
                Button("ask.yes") { feedback = true }.buttonStyle(.bordered)
                Button("ask.no") { feedback = false }.buttonStyle(.bordered)
                Spacer()
            }
            Button("ask.report_issue") { feedback = false }.font(.caption)
            Button(saved ? "ask.saved" : "ask.save_timeline") { save(item) }.buttonStyle(.borderedProminent).disabled(saved || item.kind == .urgent)
        }.padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card))
    }
    private var failureCard: some View { Button("ask.retry") { submit() }.frame(maxWidth: .infinity).padding().background(BMColor.cardBackground, in: RoundedRectangle(cornerRadius: BMRadius.card)) }
    private var history: some View {
        DisclosureGroup("ask.history") { ForEach(baby.nurseChatMessages.sorted { $0.date > $1.date }.prefix(10)) { message in
            VStack(alignment: .leading) { Text(message.question).font(.bmBodyMedium(13)); Text(message.answer).font(.bmBody(12)).foregroundStyle(BMColor.textSecondary) }.padding(.vertical, 5)
        } }
    }
    private var disclaimer: some View { Text("ask.disclaimer").font(.caption2).foregroundStyle(BMColor.textSecondary).multilineTextAlignment(.center).padding(.horizontal).padding(.top, 6) }
    private var inputBar: some View {
        VStack(spacing: 8) {
            TextField("ask.placeholder", text: $draft, axis: .vertical)
                .textFieldStyle(BMTextFieldStyle())
                .onChange(of: draft) { _, value in
                    if response == nil { phase = value.isEmpty ? .empty : .composing }
                }
            Button(action: submit) {
                Text("ask.submit")
                    .font(.bmBodyMedium(15))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(baby.theme.accentColor)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || phase == .loading)
        }
        .padding()
    }
    private func submit() {
        let question = draft.trimmingCharacters(in: .whitespacesAndNewlines); guard !question.isEmpty else { return }
        submittedQuestion = question; phase = .loading; response = nil; saved = false; feedback = nil
        analytics.track("ask_submitted", properties: [:])
        let context = contextProvider.context(for: baby, including: included)
        Task { do {
            let value = try await guidance.guidance(for: question, context: context)
            await MainActor.run { response = value; phase = phase(for: value.kind); analytics.track("guidance_received", properties: [:]) }
        } catch { await MainActor.run { phase = .failure } } }
    }
    private func phase(for kind: GuidanceKind) -> Phase { switch kind { case .answer: .answer; case .unsupported: .unsupported; case .urgent: .urgent; case .missingContext: .missingContext } }
    private func save(_ item: GuidanceResponse) {
        do { try timelineWriter(modelContext).saveGuidance(question: submittedQuestion, response: item, for: baby); saved = true; analytics.track("guidance_saved_to_timeline", properties: [:]) } catch { phase = .failure }
    }
}

#Preview { NavigationStack { AskNurseView(baby: Baby(name: "Mia", sex: "female", dateOfBirth: .now.addingTimeInterval(-15_552_000))) } }
