import SwiftUI

/// Developer-only catalogue for reviewing artwork through RenderLibraryQA.
/// This file lives outside Sources and must never be included in the customer app.
struct VisualLibraryBrowser: View {
    var palette: StudioPalette = .album
    var motionAmount: Double = 1
    @State private var expanded = false
    @State private var query = ""
    @State private var family: VisualLibraryFamily?
    @State private var selected: VisualMotif = .signatureRibbon
    @State private var previewPlaying = false
    @State private var previewAnchor = Date()
    @State private var progress = 0.42
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(palette: StudioPalette = .album, motionAmount: Double = 1, initiallyExpanded: Bool = false) {
        self.palette = palette
        self.motionAmount = motionAmount
        _expanded = State(initialValue: initiallyExpanded)
    }

    private var filtered: [VisualMotif] {
        VisualMotif.allCases.filter { motif in
            (family == nil || motif.family == family) &&
            (query.isEmpty || (motif.title + " " + motif.aliases + " " + motif.family.rawValue)
                .localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            if expanded {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Every phrase gets a visual moment. Imagery follows the lyric; abstract signatures give all other phrases their own form.")
                        .font(.system(size: 13)).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 12) {
                        TextField("Find a visual or lyric word", text: $query)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("Search the visual library")
                        Picker("Family", selection: $family) {
                            Text("All families").tag(Optional<VisualLibraryFamily>.none)
                            ForEach(VisualLibraryFamily.allCases) { item in
                                Text(item.rawValue).tag(Optional(item))
                            }
                        }.labelsHidden().frame(width: 195)
                    }
                    HStack(alignment: .top, spacing: 18) {
                        ScrollView {
                            if filtered.isEmpty {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("No matching visuals").font(.system(size: 14, weight: .semibold))
                                    Text("Try a feeling, object or another lyric word.").font(.system(size: 12)).foregroundStyle(.secondary)
                                    Button("Clear search") { query = ""; family = nil }.buttonStyle(.borderless)
                                }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
                            } else {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
                                    ForEach(filtered, id: \.rawValue) { motif in
                                        VisualLibraryTile(motif: motif, palette: palette, selected: selected == motif) {
                                            selected = motif
                                            progress = 0.42
                                            previewAnchor = Date()
                                        }
                                    }
                                }
                            }
                        }.frame(height: 342)
                        VStack(alignment: .leading, spacing: 9) {
                            TimelineView(.animation(minimumInterval: 1 / 30, paused: !previewPlaying)) { timeline in
                                let elapsed = max(0, timeline.date.timeIntervalSince(previewAnchor)).truncatingRemainder(dividingBy: 3.2)
                                let p = previewPlaying ? min(1, elapsed / 2.4) : progress
                                VisualCueArtwork(cue: VisualCue(motif: selected, anchor: 0, end: 2, broken: false),
                                                 progress: p, elapsed: p * 2.4, reducedMotion: reduceMotion || motionAmount == 0, palette: palette, motionAmount: motionAmount)
                                    .scaleEffect(0.54).frame(width: 238, height: 220)
                                    .background(Color(red: 0.025, green: 0.023, blue: 0.032), in: RoundedRectangle(cornerRadius: 12))
                            }
                            HStack {
                                Text(selected.title).font(.system(size: 16, weight: .semibold))
                                Spacer()
                                Button(previewPlaying ? "Pause" : "Play") {
                                    if previewPlaying {
                                        let elapsed = max(0, Date().timeIntervalSince(previewAnchor)).truncatingRemainder(dividingBy: 3.2)
                                        progress = min(1, elapsed / 2.4)
                                    }
                                    previewPlaying.toggle()
                                    previewAnchor = Date().addingTimeInterval(-progress * 2.4)
                                }.buttonStyle(.borderless)
                            }
                            Slider(value: $progress, in: 0...1) { Text("Artwork progress") }
                                .disabled(previewPlaying).accessibilityLabel("Artwork progress")
                            Text(selected.isSignature ? "An abstract form for any lyric or language. Its identity stays consistent throughout the phrase."
                                 : "Appears for: " + selected.aliases.split(separator: " ").prefix(7).joined(separator: ", "))
                                .font(.system(size: 11)).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }.frame(width: 238)
                    }
                    Text("\(filtered.count) of \(VisualMotif.allCases.count) visuals · follows your palette · motion respects your Mac settings")
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                }.padding(.top, 14)
            }
        } label: {
            HStack {
                Text("Visual library").font(.system(size: 14, weight: .semibold))
                Spacer()
                Text("\(VisualMotif.allCases.count) treatments").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .onChange(of: expanded) { _, open in if !open { previewPlaying = false } }
        .onDisappear { previewPlaying = false }
        .padding(16)
        .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary.opacity(0.1), lineWidth: 1))
    }
}

private struct VisualLibraryTile: View {
    let motif: VisualMotif
    let palette: StudioPalette
    let selected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(spacing: 3) {
                VisualCueArtwork(cue: VisualCue(motif: motif, anchor: 0, end: 2, broken: false),
                                 progress: 0.42, elapsed: 0.8, reducedMotion: true, palette: palette)
                    .scaleEffect(0.22).frame(width: 96, height: 92)
                Text(motif.title).font(.system(size: 11, weight: selected ? .semibold : .regular))
                    .lineLimit(1).frame(maxWidth: .infinity)
            }
            .padding(5)
            .contentShape(RoundedRectangle(cornerRadius: 10))
            .background(selected ? Color.accentColor.opacity(0.16) : Color.clear, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(selected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(motif.title + ", " + motif.family.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help("Preview \(motif.title.lowercased())")
    }
}
