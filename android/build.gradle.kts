allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// superwallkit_flutter 2.5.0 pins compileSdkVersion 34, but the androidx.activity
// 1.10.1 it pulls in requires 35+, which fails checkDebugAarMetadata. Raise any
// plugin still compiling against an older API until upstream catches up. Set
// reflectively: AGP 9 dropped the legacy extension types this would otherwise need.
subprojects {
    val raiseCompileSdk: () -> Unit = {
        val androidExt = extensions.findByName("android")
        if (androidExt != null) {
            val current =
                runCatching {
                    androidExt.javaClass.methods
                        .firstOrNull { it.name == "getCompileSdk" && it.parameterCount == 0 }
                        ?.invoke(androidExt) as? Int
                }.getOrNull()
            if (current != null && current < 36) {
                runCatching {
                    androidExt.javaClass.methods
                        .firstOrNull { it.name == "setCompileSdk" && it.parameterCount == 1 }
                        ?.invoke(androidExt, 36)
                    logger.lifecycle("[compileSdk-fix] ${project.name}: $current -> 36")
                }
            }
        }
    }
    // The evaluationDependsOn above means some projects are already evaluated here,
    // and afterEvaluate would throw for those.
    if (state.executed) raiseCompileSdk() else afterEvaluate { raiseCompileSdk() }
}
