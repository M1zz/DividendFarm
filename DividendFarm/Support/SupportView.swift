import LeeoKit
import SwiftUI

struct SupportView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<FarmSpec>() }
                }
                Section { LeeoSupportSection<FarmSpec>() }
            }
            .navigationTitle("의견과 지원")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("닫기") { dismiss() } }
            }
        }
    }
}
