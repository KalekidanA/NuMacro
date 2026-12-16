// Sources/App/DataErrorView.swift — shown when saved data can't be opened, so nothing gets overwritten.
import SwiftUI

struct DataErrorView: View {
    var body: some View {
        ContentUnavailableView(
            "We couldn't open your data",
            systemImage: "externaldrive.badge.exclamationmark",
            description: Text("Your data hasn't been deleted. Close NuMacro, check that your iPhone has free storage, then open it again. If this keeps happening, write to support@thalorlabs.app.")
        )
    }
}

#Preview {
    DataErrorView()
}
