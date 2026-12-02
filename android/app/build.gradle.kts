import groovy.json.JsonSlurper
import java.util.Properties
import java.io.File

plugins {
    id("com.android.application")
    // Built-in Kotlin（AGP 9+）：不再应用 org.jetbrains.kotlin.android。
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

repositories {
    maven {
        url = uri(findRustlsPlatformVerifierProject())
        metadataSources {
            artifact()
            mavenPom()
        }
    }
}

fun findRustlsPlatformVerifierProject(): String {
    val dependencyText = providers.exec {
        workingDir = File(project.rootDir, "../")
        commandLine(
            "cargo",
            "metadata",
            "--format-version",
            "1",
            "--filter-platform",
            "aarch64-linux-android",
            "--manifest-path",
            "rust/Cargo.toml",
        )
    }.standardOutput.asText.get()

    val dependencyJson = JsonSlurper().parseText(dependencyText) as Map<*, *>
    val packages = dependencyJson["packages"] as List<*>
    val manifestPath = packages
        .mapNotNull { it as? Map<*, *> }
        .first { it["name"] == "rustls-platform-verifier-android" }["manifest_path"] as String

    return File(File(manifestPath).parentFile, "maven").path
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }
}

// ---------------------------------------------------------------------------
// QNN（Qualcomm HTP NPU）超分后端接线，结构对齐 HaoweiLi97/mihon_img_upscale
// 的 app/build.gradle.kts（Apache License 2.0）。
//
// - QNN 运行时（libQnnHtp*.so / libQnnSystem.so）来自 Maven Central 的
//   qnn-runtime AAR，不需要本地 SDK。
// - DLC→context 的设备端编译器 libQnnModelDlc.so 与编译期头文件来自本地
//   QAIRT SDK 2.49.0.260730：local.properties 的 `qnn.sdk.dir`、Gradle 属性
//   `-PqnnSdkDir=...` 或环境变量 QNN_SDK_ROOT 三选一。
// - 没有 SDK 时：C++ 侧以 stub 形态编译（ROSSI_ENABLE_QNN=0，运行时自报
//   不可用），libQnnModelDlc.so 不打包 —— CI 无凭据也能出完整功能的包，
//   只是 NPU 后端在运行时报「不可用」。发布 NPU 包必须在有 SDK 的机器上构建。
// - Skel 体积裁剪：`-PqnnHtpArchitectures=69,79`（默认 69,79，即骁龙 8+ Gen 1
//   与 8 Elite 两档验证目标；写 `all` 保留全部 v69/v73/v75/v79/v81）。
// ---------------------------------------------------------------------------

val localProperties = Properties()
val localPropertiesFile = rootProject.file("local.properties")
if (localPropertiesFile.exists()) {
    localPropertiesFile.inputStream().use { localProperties.load(it) }
}

val qnnSdkDir = providers.gradleProperty("qnnSdkDir").orNull
    ?: localProperties.getProperty("qnn.sdk.dir")
    ?: System.getenv("QNN_SDK_ROOT")
val qnnSdkRoot = qnnSdkDir?.takeIf { it.isNotBlank() }?.let { file(it) }

// QNN 运行库不再动态 staging：与 qnn.sdk.dir 头文件同源同版的 so 直接放
// src/main/jniLibs/arm64-v8a/（gitignore 的 libQnn*，见 runbook §0），
// merge 天然收进 APK；CI 无此目录时 APK 不含 QNN 运行库，运行时如实报不可用。

// HTP Skel/Stub 裁剪：每个架构约 13-19 MB，全部打包约 +55 MB。
// v68 不在受支持列表（QualcommHtp 只认 69/73/75/79/81），同样进裁剪候选。
val qnnHtpArchitectures = providers.gradleProperty("qnnHtpArchitectures").orNull ?: "69,79"
val qnnAllHtpArchitectures = listOf(68, 69, 73, 75, 79, 81)
val qnnKeptHtpArchitectures = if (qnnHtpArchitectures.trim().equals("all", ignoreCase = true)) {
    qnnAllHtpArchitectures
} else {
    qnnHtpArchitectures.split(',').mapNotNull { it.trim().toIntOrNull() }
}
val qnnTrimmedLibraries = buildList {
    // 只用 HTP 一条后端：DSP（v66）与 GPU 后端的库整组剔除（约 -13 MB）。
    addAll(
        listOf(
            "lib/**/libQnnDsp.so",
            "lib/**/libQnnDspV66Skel.so",
            "lib/**/libQnnDspV66Stub.so",
            "lib/**/libQnnGpu.so",
        ),
    )
    addAll(
        qnnAllHtpArchitectures
            .filter { it !in qnnKeptHtpArchitectures }
            .flatMap { listOf("lib/**/libQnnHtpV${it}Skel.so", "lib/**/libQnnHtpV${it}Stub.so") },
    )
}

android {
    // Rossi 使用独立 applicationId，与 Breeze 并存；compileSdk 跟随上游要求升级到 37。
    namespace = "com.hibernalglow.rossi"
    // androidx.core 1.19.0 起要求依赖方至少用 API 37 编译（AAR metadata 校验）
    compileSdk = 37
    ndkVersion = "29.0.14206865"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_21
        targetCompatibility = JavaVersion.VERSION_21
        isCoreLibraryDesugaringEnabled = true
    }

    java {
        toolchain {
            languageVersion.set(JavaLanguageVersion.of(21))
        }
    }

    defaultConfig {
        applicationId = "com.hibernalglow.rossi"
        // sentry v10 原生层要求 API 26+，Flutter 默认 24 会导致 release 构建失败
        minSdk = 26
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName

        externalNativeBuild {
            cmake {
                if (qnnSdkRoot != null) {
                    arguments += "-DQNN_SDK_DIR=${qnnSdkRoot.absolutePath}"
                }
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/realsr_qnn/CMakeLists.txt")
            version = "3.22.1"
        }
    }

    // release 签名可用性：key.properties（git-crypt）未解锁 / 属性缺失时回退
    // debug 签名 —— 本机验收包可装可跑；CI 解密后属性齐全，行为不变。
    val releaseSigningAvailable = keystorePropertiesFile.exists() &&
        keystoreProperties.getProperty("keyAlias") != null &&
        keystoreProperties.getProperty("storeFile") != null

    signingConfigs {
        create("release") {
            if (releaseSigningAvailable) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreProperties.getProperty("storeFile")?.let { project.file(it) }
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (releaseSigningAvailable) {
                signingConfigs["release"]
            } else {
                logger.lifecycle("release signing unavailable (key.properties missing/unlocked?); falling back to debug signing")
                signingConfigs.getByName("debug")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }

    packaging {
        jniLibs {
            // 等价于原来的 android:extractNativeLibs="true"（AGP 9 已禁止在
            // manifest 里写该属性）：waifu2x CLI 的 .so 必须解包到
            // nativeLibraryDir 才能被 Process.run 直接执行。
            useLegacyPackaging = true
        }
    }
}

// kotlinOptions 在 Kotlin 2.2+ 已废弃，改用 compilerOptions
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_21
    }
}

flutter {
    source = "../.."
}

//configurations.all {
//    resolutionStrategy {
//        force("androidx.core:core:1.16.0")
//        force("androidx.core:core-ktx:1.16.0")
//    }
//}

dependencies {
    // 添加核心库脱糖依赖
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    implementation("rustls:rustls-platform-verifier:0.1.1")
    // QNN 运行库不来自 AAR：与 qnn.sdk.dir 头文件同源同版的 so 预置于
    // src/main/jniLibs/arm64-v8a/（gitignore 的 libQnn*）。混版本会在设备端
    // contextCreate 报 INVALID_CONFIG。CI 无这些 so，运行时如实报不可用。
}
