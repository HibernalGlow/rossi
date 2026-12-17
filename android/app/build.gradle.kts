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
        url = uri("https://github.com/rustls/rustls-platform-verifier/raw/maven-archive/android-release-support/maven/")
    }
}

abstract class RustlsPlatformVerifierVersion : ValueSource<String, RustlsPlatformVerifierVersion.Params> {
    interface Params : ValueSourceParameters {
        val lockFile: RegularFileProperty
    }

    companion object {
        const val CRATE_NAME = "rustls-platform-verifier-android"
    }

    override fun obtain(): String {
        val lines = parameters.lockFile.get().asFile.readLines()
        val nameIndex = lines.indexOfFirst { it.trim() == "name = \"$CRATE_NAME\"" }
        val version = lines.drop(nameIndex + 1)
            .firstOrNull { it.trimStart().startsWith("version = ") }
            ?.substringAfter('"', "")
            ?.substringBefore('"', "")
            ?.takeIf { it.isNotEmpty() }
        return version ?: error("$CRATE_NAME not found in Cargo.lock")
    }
}

val rustlsPlatformVerifierVersion = providers.of(RustlsPlatformVerifierVersion::class.java) {
    parameters.lockFile.set(rootProject.layout.projectDirectory.file("../rust/Cargo.lock"))
}

configurations.configureEach {
    resolutionStrategy.eachDependency {
        if (requested.group == "org.rustls" && requested.name == "rustls-platform-verifier") {
            useVersion(rustlsPlatformVerifierVersion.get())
            because("Android verifier version must match Cargo.lock")
        }
    }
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
        // Flutter Gradle Plugin 在 apply 阶段把 ndk.abiFilters 重置为全量 ABI；
        // 按 --target-platform 重建，release 默认只打 arm64-v8a。（本文件在插件 apply 之后执行。）
        val requestedAbis = (project.findProperty("target-platform") as String?)
            ?.split(',')
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            ?.map { platform ->
                when (platform) {
                    "android-arm" -> "armeabi-v7a"
                    "android-arm64" -> "arm64-v8a"
                    "android-x64" -> "x86_64"
                    else -> throw GradleException("未知的 Flutter target-platform：$platform")
                }
            }
            .orEmpty()
        if (requestedAbis.isNotEmpty()) {
            ndk {
                abiFilters.clear()
                abiFilters.addAll(requestedAbis)
            }
        }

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

    // -----------------------------------------------------------------------
    // 签名：debug / profile / release 共用同一把发布密钥。
    //
    // 三个 buildType 的 applicationId 完全相同（文件末尾的 afterEvaluate 门禁
    // 会拦住任何给某个 buildType 加 applicationIdSuffix 的改动）。Android 只按
    // 包名认应用，包名相同而签名不同就是「同名不同人」：`flutter run` 出来的
    // debug 包装不到已装的 release 包上（INSTALL_FAILED_UPDATE_INCOMPATIBLE），
    // 唯一出路是卸载重装 —— 而卸载会连 /data/user/0/com.hibernalglow.rossi
    // 整个删掉，书库、阅读进度、Ptilo 收藏一起没。所以包名一致就必须签名一致。
    //
    // key.properties（gitignore）缺失、或里面指的 keystore 找不到时，三个
    // buildType 一起回退 debug 签名：仍然是「三者一致」，只是这种包覆盖不了
    // 正式签名的安装。宁可整体降级，也不要出现三个 buildType 各签各的。
    // -----------------------------------------------------------------------
    val keystoreStoreFile = keystorePropertiesFile.takeIf { it.isFile }?.let { propsFile ->
        keystoreProperties.getProperty("storeFile")?.let { declared ->
            // storeFile 的基准目录不统一：有的写法相对 key.properties 自身所在
            // 目录，有的相对 :app 的 projectDir（本仓就是 `../Breeze-key.keystore`，
            // 即 android/Breeze-key.keystore）。三个基准都试，找到哪个算哪个。
            listOf(
                File(propsFile.parentFile, declared),
                File(File(propsFile.parentFile, "app"), declared),
                project.file(declared),
            ).firstOrNull { it.isFile }
        }
    }

    val releaseSigningAvailable = keystorePropertiesFile.isFile &&
        keystoreProperties.getProperty("keyAlias") != null &&
        keystoreStoreFile != null

    signingConfigs {
        create("release") {
            if (releaseSigningAvailable) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = keystoreStoreFile
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    val sharedSigning = if (releaseSigningAvailable) {
        signingConfigs["release"]
    } else {
        logger.lifecycle(
            "release signing unavailable (key.properties missing/unlocked or keystore not found); " +
                "debug/profile/release all fall back to the debug key",
        )
        signingConfigs.getByName("debug")
    }

    buildTypes {
        getByName("debug").signingConfig = sharedSigning
        // profile 由 Flutter Gradle 插件在 apply 阶段创建（initWith(debug)），
        // 必须显式覆盖签名，否则它继承 debug 的签名而与 release 分叉。
        getByName("profile").signingConfig = sharedSigning
        getByName("release") {
            signingConfig = sharedSigning
            // 体积优先：R8 + 资源回收；keep 规则由各 AAR 的 consumer-rules 与本文件提供。
            isMinifyEnabled = true
            isShrinkResources = true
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

// 门禁：debug / profile / release 必须共用同一个 applicationId。
//
// 「debug 和正式版并存」的老习惯是给 debug 加 applicationIdSuffix —— 那会让
// 同一台设备上出现两套 /data/user/0/<包名>，用户以为在同一个 app 里，实际数据
// 分裂成两份。本仓明确不采用：要并存就分发成两个不同的应用，而不是同一个应用
// 的两副皮。这条门禁和上面的「三个 buildType 共用一把签名」是一对，缺一个就
// 会重新长出数据不一致。
afterEvaluate {
    // 用 extensions 取 ApplicationExtension，而不是 Project.android 访问器：
    // AGP 9 已把后者标为 deprecated（AGP 10 移除），而本工程 gradle.properties
    // 里还是 android.newDsl=false 的旧 DSL。
    val app = extensions.getByType(com.android.build.api.dsl.ApplicationExtension::class.java)
    val mainApplicationId = app.defaultConfig.applicationId
    app.buildTypes.forEach { buildType ->
        check(buildType.applicationIdSuffix == null) {
            "buildType '${buildType.name}' 设置了 applicationIdSuffix=" +
                "'${buildType.applicationIdSuffix}'；debug / profile / release 必须共用包名 " +
                "$mainApplicationId，否则同一台设备上会分裂成两套数据目录。"
        }
    }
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
    implementation("org.rustls:rustls-platform-verifier")
    // QNN 运行库不来自 AAR：与 qnn.sdk.dir 头文件同源同版的 so 预置于
    // src/main/jniLibs/arm64-v8a/（gitignore 的 libQnn*）。混版本会在设备端
    // contextCreate 报 INVALID_CONFIG。CI 无这些 so，运行时如实报不可用。
}
