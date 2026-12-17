package com.colibry.desktop.linux

internal enum class LinuxDistro(
    val id: String,
    val title: String,
    val release: String,
    registryImage: String,
    manifest: String,
    val layerDigest: String,
    val layerBytes: Long,
    val storageGb: Long,
    /** Regex alternation matched against ID= in the guest's /etc/os-release. */
    val osReleaseIds: String,
) {
    FEDORA("fedora", "Fedora", "44", "registry.fedoraproject.org/fedora",
        "bb8a95e48d4adbca5b1fc0d306115de74535b8675cdf62b2f5f0fd81f21f587d",
        "63a8d285be1c01411b3d45ef3af5b128cea91d1a70a6aeae46911cd1a3136a61", 68_160_155, 6, "fedora"),
    LUBUNTU("ubuntu", "Lubuntu", "24.04 LTS", "docker.io/library/ubuntu",
        "cd04f18ea6639206fcecf4c148bde909cd08098e1d0569117c2af59242059558",
        "6542099f24f28e8effaa18375a01b636d7898b6807da55b7c2d7a7a8d9eb103c", 28_965_318, 4, "ubuntu"),
    DEBIAN("debian", "Debian", "13", "docker.io/library/debian",
        "65d15c0ac2dd6639a130a05ffaf36b9d60697ef8d07125d79aecaaa9871bc97b",
        "48fb00926fe468d83ca04ee6775f36350d17e0f328dfcb03aadb5de0c52ae3f6", 30_198_034, 4, "debian"),
    ALPINE("alpine", "Alpine", "3.23", "docker.io/library/alpine",
        "5dda816445facf5f7282dc7689a333278834c74265ba25db2e2eb90509e3a9dd",
        "0aeae9e5c96856ad8a51ac2a81bf4ce73766c2199992b92fd9302dd7ec7a38de", 4_190_221, 2, "alpine"),
    MANJARO("manjaro", "Manjaro", "Rolling", "docker.io/manjarolinux/base",
        "bbf1f1d746f28e138eea610e140d2f28cbb5b7c5da2fbff034b883527aa604e9",
        "58ad12dafac8a5be307750c8a759836e3a93597af2e6b2b7bd6288b17caecf9f", 315_343_668, 5, "manjaro"),
    KALI("kali", "Kali", "Rolling", "docker.io/kalilinux/kali-rolling",
        "007d88a0c53beea522372fcb259cf07e2134e1fbeb10ac5dcfdaf2b56a3ee8cd",
        "cb5dbc321a1fb279603a08190c92b356cc3366f18e6fa074c81578f1cece4482", 53_217_029, 5, "kali"),
    OPENSUSE("opensuse", "openSUSE", "Tumbleweed", "docker.io/opensuse/tumbleweed",
        "83efa1d3f76a18561fcee39b587997f71d992dec272bc50b79f429578ac8eeec",
        "b0518d3388720b63d4ab1a1209b32bf6b3cddca8e2e9aa3f68951a0eaaec7eae", 40_778_291, 5,
        "opensuse|opensuse-tumbleweed"),
    ARCH_ARM("arch", "Arch", "ARM", "docker.io/menci/archlinuxarm",
        "9252064928dcc45f46e7e8f02c5f671e8a88a49f2d23cface8c6fc59ad43ad69",
        "0dcf9f55caa10abb5f513cedcd4eaa7bd9ba109a6a7c3489e148ebde87bed602", 201_330_011, 4,
        "arch|archarm"),
    ALPINE_TINY("alpine-tiny", "Alpine Tiny", "3.23", "docker.io/library/alpine",
        "5dda816445facf5f7282dc7689a333278834c74265ba25db2e2eb90509e3a9dd",
        "0aeae9e5c96856ad8a51ac2a81bf4ce73766c2199992b92fd9302dd7ec7a38de", 4_190_221, 2, "alpine");

    val alias get() = "colibry-$id"
    val image = "$registryImage@sha256:$manifest"
    val server get() = if (this == LUBUNTU || this == DEBIAN || this == KALI) "Xtigervnc" else "Xvnc"
    val desktop get() = when (this) {
        LUBUNTU -> "LXQt"
        ALPINE_TINY -> "Openbox"
        else -> "Xfce"
    }

    companion object {
        fun fromId(id: String?) = entries.firstOrNull { it.id == id } ?: FEDORA
    }
}
