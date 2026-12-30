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
subprojects {
    if (project.name != "app" && !project.state.executed) {
        afterEvaluate {
            extensions.findByName("android")?.let { ext ->
                try {
                    val getCompileSdk = ext.javaClass.getMethod("getCompileSdk")
                    val current = (getCompileSdk.invoke(ext) as? Int) ?: 0
                    if (current < 35) {
                        val setCompileSdk = ext.javaClass.getMethod("setCompileSdk", Int::class.javaObjectType)
                        setCompileSdk.invoke(ext, 35)
                    }
                } catch (_: Exception) {
                    try {
                        val compileSdkMethod = ext.javaClass.getMethod("compileSdkVersion", Int::class.javaPrimitiveType)
                        compileSdkMethod.invoke(ext, 35)
                    } catch (_: Exception) {}
                }
                try {
                    val getDefaultConfig = ext.javaClass.getMethod("getDefaultConfig")
                    val defaultConfig = getDefaultConfig.invoke(ext)
                    val getConsumer = defaultConfig.javaClass.getMethod("getConsumerProguardFiles")
                    @Suppress("UNCHECKED_CAST")
                    val files = getConsumer.invoke(defaultConfig) as? MutableCollection<java.io.File>
                    files?.removeIf { !it.exists() }
                } catch (_: Exception) {}
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
