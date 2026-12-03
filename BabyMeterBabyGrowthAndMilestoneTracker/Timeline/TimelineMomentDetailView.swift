import SwiftUI
import SwiftData

struct TimelineMomentDetailView: View {
    @Bindable var moment: TimelineMoment
    let baby: Baby
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var image: UIImage?
    @State private var attachments: [MediaAttachment] = []
    private let analytics: any AnalyticsTracking = LocalAnalyticsTracker()

    var body: some View {
        Form {
            if let displayedImage = image, attachments.isEmpty {
                BabyMeterMediaDisplay(mediaItems: [], fallbackImage: displayedImage)
                Button("Remove photo", role: .destructive) { removeLegacyPhoto() }
            }
            if editing { Section("Media") { MediaAttachmentPicker(attachments: $attachments) } }
            else if !attachments.isEmpty { Section("Media") { BabyMeterMediaDisplay(mediaItems: attachments) } }
            Section {
                if editing { TextField("Title", text: $moment.title); TextField("Note", text: $moment.text, axis: .vertical); DatePicker("Date", selection: $moment.date, displayedComponents: .date); TextField("Tags, separated by commas", text: tagsBinding) }
                else { Text(moment.title.isEmpty ? "A little moment" : moment.title).font(.title2.bold()); if !moment.text.isEmpty { Text(moment.text) }; LabeledContent("Date", value: moment.date.formatted(date: .long, time: .omitted)); LabeledContent("Age", value: ageText); if !moment.tags.isEmpty { Text(moment.tags.map { "#\($0)" }.joined(separator: "  ")).foregroundStyle(baby.theme.accentColor) } }
            }
            if let milestoneID = moment.milestoneID, let value = MilestoneSeedData.all.first(where: { $0.id == milestoneID }) { Section("Linked milestone") { Text(value.description) } }
            Section { Toggle("Favorite", isOn: $moment.isFavorite).onChange(of: moment.isFavorite) { try? context.save(); analytics.track("moment_favorited", properties: ["kind": moment.kind.rawValue]) }; ShareLink(item: shareText, subject: Text(moment.title), message: Text("Shared privately from BabyMeter")); Button("Delete from Timeline", role: .destructive) { confirmDelete = true } }
        }
        .navigationTitle("Moment")
        .toolbar { Button(editing ? "Save" : "Edit") { if editing { updateAge(); moment.updatedAt = .now; moment.mediaAttachmentsData = MediaAttachmentCodec.encode(attachments); try? context.save(); analytics.track("moment_edited", properties: ["kind": moment.kind.rawValue]) }; editing.toggle() } }
        .task { image = await MemoryPhotoStore.shared.thumbnail(named: moment.photoFilename, legacy: moment.legacyPhotoData, maxPixels: 1600); attachments = MediaAttachmentCodec.decode(moment.mediaAttachmentsData) }
        .confirmationDialog("Delete this Timeline moment?", isPresented: $confirmDelete, titleVisibility: .visible) { Button("Delete from Timeline", role: .destructive) { try? TimelineRepository(context: context).deleteProjection(moment); analytics.track("moment_deleted", properties: ["kind": moment.kind.rawValue]); dismiss() }; Button("Cancel", role: .cancel) { } } message: { Text("The original record, if any, will stay safely in its feature.") }
    }
    private var tagsBinding: Binding<String> { Binding(get: { moment.tags.joined(separator: ", ") }, set: { moment.tags = $0.split(separator: ",").map(String.init) }) }
    private var ageText: String { let age = moment.ageSnapshot; return age.months == 0 ? "\(age.days) days" : "\(age.months) months, \(age.days) days" }
    private var shareText: String { [moment.title, moment.text, moment.date.formatted(date: .long, time: .omitted)].filter { !$0.isEmpty }.joined(separator: "\n\n") }
    private func updateAge() { let age = TimelineAgeSnapshot.make(birthDate: baby.dateOfBirth, momentDate: moment.date); moment.ageMonths = age.months; moment.ageDays = age.days }
    private func removeLegacyPhoto() {
        moment.photoFilename = nil
        moment.legacyPhotoData = Data()
        try? context.save()
        image = nil
    }
}
