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

// App module already uses compileSdk = 37. Flutter plugin subprojects may still
// declare a lower compileSdk and fail AAR metadata checks (e.g. lStar / androidx).
// Lift those modules only; use modern `compileSdk`, not legacy compileSdkVersion.
// Note: evaluationDependsOn(":app") may already have evaluated :app, so we
// must not call afterEvaluate on an already-evaluated project.
val minCompileSdk = 37
fun Project.liftCompileSdkIfNeeded() {
    val android = extensions.findByName("android") ?: return
    try {
        val getCompileSdk = android.javaClass.methods.firstOrNull {
            it.name == "getCompileSdk" && it.parameterCount == 0
        } ?: return
        val setCompileSdk = android.javaClass.methods.firstOrNull {
            it.name == "setCompileSdk" &&
                it.parameterCount == 1 &&
                (it.parameterTypes[0] == Int::class.javaPrimitiveType || it.parameterTypes[0] == Integer::class.java)
        } ?: return

        val current = getCompileSdk.invoke(android) as? Int ?: return
        if (current in 1 until minCompileSdk) {
            setCompileSdk.invoke(android, minCompileSdk)
            logger.lifecycle("${path}: lifted compileSdk $current -> $minCompileSdk")
        }
    } catch (e: Exception) {
        logger.info("${path}: compileSdk floor skipped (${e.message})")
    }
}

subprojects {
    if (state.executed) {
        liftCompileSdkIfNeeded()
    } else {
        afterEvaluate { liftCompileSdkIfNeeded() }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
