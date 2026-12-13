# Nixarchy in Try Nixarchy

Try Nixarchy runs [Nixarchy](https://github.com/olafkfreund/nixarchy), a NixOS desktop, in the same VM and app as Try Omarchy. The other guides in this manual were written for Omarchy; where they differ, this page wins.

- **First start.** The app downloads the Nixarchy image (about 9 GB) and checks every part before it creates the VM.
- **Signing in.** The user is `nixarchy` with the password `nixarchy`. Change it with `passwd` after your first login.
- **Mac integrations.** The guest has none yet: no clipboard sharing, Touch ID, camera, battery, time zone or settings sync.
- **Versions.** The launcher shows no guest versions, because nothing in the guest reports them yet.
- **A VM made from Omarchy.** If this app made a VM from Omarchy before, it refuses to start it. Reset the VM to start Nixarchy; resetting deletes that VM.
