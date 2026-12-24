import SwiftUI

// Which drawing stands for which of the app's own things. Kept apart from Icons.swift, which the share
// extension also uses.

extension FirstMoment {
    var icon: BMIcon { catalogItem?.icon ?? .sparkle }
}

extension GuideTopic {
    var icon: BMIcon { BMIcon(rawValue: rawValue) ?? .guide }
}

extension MilestoneArea {
    var icon: BMIcon { BMIcon(rawValue: rawValue) ?? .sparkle }
}

extension Concern {
    var icon: BMIcon { BMIcon(rawValue: rawValue) ?? .sparkle }
}
