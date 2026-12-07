## Summary

<!-- Briefly describe what this PR changes and why. -->

## Testing performed

<!-- Note the commands you ran (for example `swift test`) and any manual or UI checks. -->

## Checklist

- [ ] `swift test` passes locally
- [ ] `IslandCore` stays free of AppKit, Carbon, Herdr, and I/O dependencies
- [ ] Any delivery/submission rules live in `DeliveryPolicy` (`Sources/IslandCore/Delivery.swift`)
- [ ] Any compose UI changes apply to the shared `DeliveryComposerCard` (`Sources/IslandApp/DeliveryComposerCard.swift`)
- [ ] No undocumented network access, telemetry, analytics, or background services/LaunchAgents added
- [ ] If UI changed, regenerated `--render` fixtures and site shots (`Scripts/make-site-shots.py`, `Scripts/make-og-cards.py`) and verified `python3 Scripts/check-site.py site`
