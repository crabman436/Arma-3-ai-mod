// The extension aic_jev belongs in the root of the mod folder (extension/aic_jev/README.md). Only `hemtt release`
// runs this; the licences of the packages in it have to go along.
let dist = HEMTT_RFS.join("extension").join("aic_jev").join("dist");
for name in ["aic_jev_x64.dll", "aic_jev_x64.so", "THIRD_PARTY_NOTICES.txt"] {
    let file = dist.join(name);
    if !file.is_file() {
        fatal("missing: " + file);
    }
    if !file.copy(HEMTT_OUT.join(name)) {
        fatal("could not copy " + file);
    }
}
