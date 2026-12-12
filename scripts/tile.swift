// Sends a debug tile command to a running TileTok.
// Usage: swift scripts/tile.swift <action> [bundle id]
import Foundation

let object = CommandLine.arguments.dropFirst().joined(separator: " ")
DistributedNotificationCenter.default().postNotificationName(
    Notification.Name("com.schukin.tiletok.tile"), object: object, userInfo: nil, deliverImmediately: true
)
