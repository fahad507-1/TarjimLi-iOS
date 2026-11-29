// SPDX-License-Identifier: AGPL-3.0-only
// StreamDisplayModesView.swift
// ترجم لي (TARJIM LI) - شاشة اللعب المدمجة وأوضاع العرض الثلاثة وشريط الحوارات السينمائي (الأقسام 4 و5 و8 و10)

import SwiftUI
import CoreVideo

/// شاشة اللعب النشطة المدمجة داخل «ترجم لي» مع أوضاع العرض الثلاثة
struct ActiveGameplayStreamView: View {
    @ObservedObject var protocolEngine = PS5ProtocolEngine.shared
    @ObservedObject var ocrService = OCRService.shared
    @ObservedObject var translationEngine = TranslationEngine.shared
    @ObservedObject var templateManager = SubtitleTemplateManager.shared
    @ObservedObject var glossaryManager = GlossaryManager.shared

    @State private var currentFrameCGImage: CGImage?
    @State private var showTopControlBar: Bool = true
    @State private var selectedNameForQuickEdit: TappableNameToken?
    @State private var quickEditArabicText: String = ""
    @State private var quickEditCategory: GlossaryCategory = .character

    var body: some View {
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let activeStyle = templateManager.activeStyle(for: templateManager.currentDisplayMode)

            ZStack {
                // الخلفية الأساسية سوداء دائماً
                Color.black.ignoresSafeArea()

                // عرض المحتوى حسب الوضع المختار من أوضاع العرض الثلاثة (القسم 5)
                switch templateManager.currentDisplayMode {
                case .normalSplit:
                    normalSplitModeLayout(size: geo.size, isLandscape: isLandscape, style: activeStyle)
                case .fullScreenGame:
                    fullScreenGameModeLayout(size: geo.size, style: activeStyle)
                case .fullScreenDialogueOnly:
                    fullScreenDialogueOnlyModeLayout(size: geo.size, style: activeStyle)
                }

                // شريط التحكم العلوي الأنيق (خالٍ تماماً من Ping أو سرعة الشبكة أو أي معلومات تقنية مزعجة)
                VStack {
                    if showTopControlBar {
                        gameplayTopControlBar
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    Spacer()
                }
                .padding(.top, 6)

                // حالة إعادة الاتصال التلقائي أو الانقطاع (القسم 3)
                if case let .reconnecting(attempt, maxAttempts) = protocolEngine.sessionState {
                    reconnectingOverlay(attempt: attempt, maxAttempts: maxAttempts)
                } else if case let .failed(message, canRetry) = protocolEngine.sessionState {
                    connectionFailedOverlay(message: message, canRetry: canRetry)
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.22)) {
                    showTopControlBar.toggle()
                }
            }
            .sheet(item: $selectedNameForQuickEdit) { token in
                quickGlossaryNameEditorSheet(token: token)
            }
            .onAppear {
                bindStreamToOCRAndTranslation()
            }
        }
    }

    // MARK: - الوضع الأول: الوضع العادي (صورة اللعبة في الأعلى + مساحة ترجمة سوداء ثابتة ومستقلة في الأسفل)
    // - لا تظهر الترجمة فوق الصورة
    // - مساحة الترجمة بخلفية سوداء وارتفاع ثابت (لا يوجد تحكم بالسحب لتغيير ارتفاع المساحة)
    // - النص في منتصف مساحة الترجمة

    @ViewBuilder
    private func normalSplitModeLayout(size: CGSize, isLandscape: Bool, style: SubtitleStyleTemplate) -> some View {
        let fixedTranslationHeight: CGFloat = isLandscape ? 165 : 235
        let videoAreaHeight = max(120, size.height - fixedTranslationHeight)

        VStack(spacing: 0) {
            // 1. صورة اللعبة في الأعلى بنسبة أبعاد 16:9 ثابتة وحواف سوداء دون قص أو تشويه
            GameStreamSurfaceView(
                currentFrameImage: currentFrameCGImage,
                isLoadingBlackScreen: ocrService.isBlackLoadingScreenPaused
            )
            .frame(width: size.width, height: videoAreaHeight)
            .background(Color.black)

            // فاصل دقيق أنيق
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)

            // 2. مساحة الترجمة المستقلة في الأسفل بخلفية سوداء وارتفاع ثابت
            ZStack {
                Color.black

                if ocrService.isBlackLoadingScreenPaused {
                    Text("شاشة تحميل — تم إيقاف قراءة النصوص مؤقتاً للحفاظ على البطارية")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white.opacity(0.45))
                } else {
                    MovieStyleDialogueStackView(
                        items: translationEngine.visibleDialogueStack,
                        isFadingOut: translationEngine.isFadingOutDueToInactivity,
                        preferences: translationEngine.preferences,
                        style: style,
                        onTapNameToken: { token in
                            openQuickNameEditor(for: token)
                        }
                    )
                    .padding(.horizontal, CGFloat(style.outerMarginHorizontal))
                }
            }
            .frame(width: size.width, height: fixedTranslationHeight)
            .background(Color.black)
        }
    }

    // MARK: - الوضع الثاني: ملء شاشة اللعبة (ترجمة جميع النصوص الإنجليزية الظاهرة فوق النص الأصلي أو أسفله)
    // هذا الوضع وحده مسؤول عن ترجمة النصوص غير الحوارية (المهمات، الأهداف، الأسلحة، المركبات، رسائل الهاتف، القوائم، الأزرار...)

    @ViewBuilder
    private func fullScreenGameModeLayout(size: CGSize, style: SubtitleStyleTemplate) -> some View {
        ZStack {
            // 1. صورة اللعبة في مساحة العرض كاملة مع الحفاظ على أبعاد 16:9 وحواف سوداء
            GameStreamSurfaceView(
                currentFrameImage: currentFrameCGImage,
                isLoadingBlackScreen: ocrService.isBlackLoadingScreenPaused
            )
            .frame(width: size.width, height: size.height)

            // 2. حساب مستطيل الصورة الفعلي (16:9 Aspect Fit) لوضع الترجمات العربية فوق النص الأصلي أو أسفله بدقة
            let fittedVideoRect = calculateAspectFitRect(containerSize: size, aspect: 16.0 / 9.0)

            ForEach(translationEngine.overlayTranslatedBlocks) { block in
                if !block.category.isDialogue {
                    let blockX = fittedVideoRect.minX + block.normalizedRect.midX * fittedVideoRect.width
                    // نضع الترجمة العربية أسفل النص الإنجليزي الأصلي مباشرةً (أو فوقه إذا كان في أقصى أسفل الشاشة) دون حجب عناصر اللعبة
                    let verticalShift: CGFloat = block.normalizedRect.minY > 0.80 ? -24 : (block.normalizedRect.height * fittedVideoRect.height + 14)
                    let blockY = fittedVideoRect.minY + block.normalizedRect.minY * fittedVideoRect.height + verticalShift

                    HUDTranslatedBadgeView(
                        block: block,
                        style: style,
                        onTapNameToken: { token in openQuickNameEditor(for: token) }
                    )
                    .position(
                        x: min(max(fittedVideoRect.minX + 110, blockX), fittedVideoRect.maxX - 110),
                        y: min(max(fittedVideoRect.minY + 24, blockY), fittedVideoRect.maxY - 24)
                    )
                }
            }

            // 3. شريط الحوارات السينمائي في الجزء السفلي من شاشة اللعبة
            VStack {
                Spacer()
                MovieStyleDialogueStackView(
                    items: translationEngine.visibleDialogueStack,
                    isFadingOut: translationEngine.isFadingOutDueToInactivity,
                    preferences: translationEngine.preferences,
                    style: style,
                    onTapNameToken: { token in
                        openQuickNameEditor(for: token)
                    }
                )
                .offset(
                    x: CGFloat(style.normalizedOffsetX * 120),
                    y: CGFloat(style.normalizedOffsetY * 120)
                )
                .padding(.horizontal, CGFloat(style.outerMarginHorizontal))
                .padding(.bottom, max(20, CGFloat(style.outerMarginVertical)))
            }
        }
    }

    // MARK: - الوضع الثالث: ملء شاشة الحوارات (شاشة سوداء بالكامل، لا تظهر صورة اللعبة ولا أي عناصر مشتتة)

    @ViewBuilder
    private func fullScreenDialogueOnlyModeLayout(size: CGSize, style: SubtitleStyleTemplate) -> some View {
        ZStack {
            // شاشة سوداء بالكامل 100%
            Color.black.ignoresSafeArea()

            // يظهر الحوار العربي فقط واسم الشخصية عند تفعيل الخيار في منتصف الشاشة بدون أي عناصر مشتتة
            MovieStyleDialogueStackView(
                items: translationEngine.visibleDialogueStack,
                isFadingOut: translationEngine.isFadingOutDueToInactivity,
                preferences: translationEngine.preferences,
                style: style,
                onTapNameToken: { token in
                    openQuickNameEditor(for: token)
                }
            )
            .padding(.horizontal, max(20, CGFloat(style.outerMarginHorizontal)))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    // MARK: - شريط التحكم العلوي (تبديل أوضاع العرض الثلاثة، تبديل المشهد الاختباري، وزر إنهاء الاتصال)

    private var gameplayTopControlBar: some View {
        HStack(spacing: 10) {
            // زر إنهاء الاتصال الواضح (القسم 3)
            Button {
                protocolEngine.stopSessionImmediately(reason: nil)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "xmark.circle.fill")
                    Text("إنهاء الاتصال")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.red.opacity(0.85))
                .clipShape(Capsule())
            }

            Spacer()

            // مبدل أوضاع العرض الثلاثة الفوري
            HStack(spacing: 4) {
                ForEach(StreamDisplayMode.allCases) { mode in
                    let isSelected = (templateManager.currentDisplayMode == mode)
                    Button {
                        withAnimation(.easeInOut(duration: 0.25)) {
                            templateManager.currentDisplayMode = mode
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: mode.iconName)
                                .font(.system(size: 11))
                            Text(mode.rawValue)
                                .font(.system(size: 11, weight: isSelected ? .bold : .medium))
                        }
                        .foregroundColor(isSelected ? .black : .white.opacity(0.85))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(isSelected ? Color.yellow : Color.white.opacity(0.10))
                        .clipShape(Capsule())
                    }
                }
            }

            // زر تبديل مشهد اللعبة لاختبار جميع الحوارات والمهمات وشاشات التحميل
            Button {
                protocolEngine.advanceInteractiveScene()
            } label: {
                Image(systemName: "forward.frame.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.yellow)
                    .padding(8)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Circle())
            }
            .accessibilityLabel("المشهد التالي")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.82))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
        .padding(.horizontal, 12)
    }

    // MARK: - نافذة تعديل كتابة الاسم بالعربية عند الضغط عليه أثناء اللعب (القسم 10)

    private func openQuickNameEditor(for token: TappableNameToken) {
        quickEditArabicText = token.arabicDisplay
        quickEditCategory = token.category
        selectedNameForQuickEdit = token
    }

    @ViewBuilder
    private func quickGlossaryNameEditorSheet(token: TappableNameToken) -> some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("تعديل طريقة كتابة الاسم في القاموس")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)

                VStack(alignment: .leading, spacing: 6) {
                    Text("الاسم الإنجليزي الأصلي:")
                        .font(.system(size: 13))
                        .foregroundColor(.gray)
                    Text(token.englishTerm)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.yellow)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("الكتابة المعتمدة بالعربية:")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white)
                    TextField("أدخل طريقة كتابة الاسم بالعربية", text: $quickEditArabicText)
                        .textFieldStyle(.plain)
                        .padding(12)
                        .background(Color.white.opacity(0.1))
                        .cornerRadius(10)
                        .foregroundColor(.white)
                }

                Picker("التصنيف", selection: $quickEditCategory) {
                    ForEach(GlossaryCategory.allCases) { cat in
                        Text(cat.rawValue).tag(cat)
                    }
                }
                .pickerStyle(.menu)
                .tint(.yellow)

                Text(quickEditCategory.ruleDescriptionArabic)
                    .font(.system(size: 12))
                    .foregroundColor(.gray)

                HStack(spacing: 12) {
                    Button {
                        glossaryManager.addOrUpdateEntry(
                            englishTerm: token.englishTerm,
                            arabicOutput: quickEditArabicText,
                            category: quickEditCategory,
                            isAutoDiscovered: false
                        )
                        translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
                        selectedNameForQuickEdit = nil
                    } label: {
                        Text("حفظ وتحديث الترجمة فوراً")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(Color.yellow)
                            .cornerRadius(12)
                    }

                    if let existing = glossaryManager.findEntry(for: token.englishTerm) {
                        Button {
                            glossaryManager.restoreDefault(id: existing.id)
                            translationEngine.refreshVisibleTranslationsAfterGlossaryEdit()
                            selectedNameForQuickEdit = nil
                        } label: {
                            Text("استعادة الافتراضي")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 13)
                                .background(Color.white.opacity(0.14))
                                .cornerRadius(12)
                        }
                    }
                }
                Spacer()
            }
            .padding(20)
            .background(Color.black.ignoresSafeArea())
            .environment(\.layoutDirection, .rightToLeft)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("إغلاق") { selectedNameForQuickEdit = nil }
                        .foregroundColor(.yellow)
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - شاشات إعادة الاتصال التلقائي والانقطاع

    private func reconnectingOverlay(attempt: Int, maxAttempts: Int) -> some View {
        VStack(spacing: 14) {
            ProgressView()
                .tint(.yellow)
                .scaleEffect(1.3)
            Text("انقطع الاتصال المفاجئ — جارٍ إعادة الاتصال تلقائياً (\(attempt)/\(maxAttempts))...")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
            Button("إنهاء الجلسة") {
                protocolEngine.stopSessionImmediately(reason: nil)
            }
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(.red)
        }
        .padding(24)
        .background(Color.black.opacity(0.9))
        .cornerRadius(18)
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.yellow.opacity(0.4), lineWidth: 1))
        .padding(24)
    }

    private func connectionFailedOverlay(message: String, canRetry: Bool) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 36))
                .foregroundColor(.yellow)
            Text("تعذر استمرار الاتصال")
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
            Text(message)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.8))
                .multilineTextAlignment(.center)

            HStack(spacing: 14) {
                if canRetry {
                    Button {
                        Task { await protocolEngine.startRemotePlaySession() }
                    } label: {
                        Text("إعادة المحاولة")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 22)
                            .padding(.vertical, 12)
                            .background(Color.yellow)
                            .cornerRadius(10)
                    }
                }
                Button {
                    protocolEngine.stopSessionImmediately(reason: nil)
                } label: {
                    Text("العودة للرئيسية")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Color.white.opacity(0.15))
                        .cornerRadius(10)
                }
            }
        }
        .padding(24)
        .background(Color.black.opacity(0.94))
        .cornerRadius(20)
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.2), lineWidth: 1))
        .padding(24)
    }

    // MARK: - ربط تدفق الفيديو بمحرك OCR ومحرك الترجمة

    private func bindStreamToOCRAndTranslation() {
        protocolEngine.onSessionTerminated = {
            ocrService.resetSessionState()
            translationEngine.wipeSessionContextOnEnd()
        }

        protocolEngine.onVideoFrameDecoded = { pixelBuffer in
            if let cgImg = InteractiveGameFrameRenderer.makeCGImage(from: pixelBuffer) {
                self.currentFrameCGImage = cgImg
            }
            let enabledCats = Set(GameTextCategory.allCases.filter { translationEngine.preferences.isCategoryEnabled($0) })
            ocrService.processStreamFrame(
                pixelBuffer,
                speedMode: translationEngine.preferences.speedAccuracyMode,
                includeNonDialogueCategories: (templateManager.currentDisplayMode == .fullScreenGame),
                enabledCategories: enabledCats
            )
        }

        ocrService.onBlocksUpdated = { blocks in
            translationEngine.processRecognizedOCRBlocks(
                blocks,
                activeDisplayMode: templateManager.currentDisplayMode
            )
        }
    }

    private func calculateAspectFitRect(containerSize: CGSize, aspect: CGFloat) -> CGRect {
        guard containerSize.width > 0 && containerSize.height > 0 else { return .zero }
        let containerAspect = containerSize.width / containerSize.height
        if containerAspect > aspect {
            let height = containerSize.height
            let width = height * aspect
            return CGRect(x: (containerSize.width - width) / 2.0, y: 0, width: width, height: height)
        } else {
            let width = containerSize.width
            let height = width / aspect
            return CGRect(x: 0, y: (containerSize.height - height) / 2.0, width: width, height: height)
        }
    }
}

// MARK: - عارض شريط الحوارات السينمائي (القسم 8: أحدث جملة بالأسفل، الجمل السابقة تتحرك للأعلى وتخفت تدريجياً، حد أقصى 3 جمل)

struct MovieStyleDialogueStackView: View {
    let items: [TranslatedDialogueItem]
    let isFadingOut: Bool
    let preferences: TranslationPreferences
    let style: SubtitleStyleTemplate
    let onTapNameToken: (TappableNameToken) -> Void

    var body: some View {
        VStack(spacing: 8) {
            if items.isEmpty {
                EmptyView()
            } else {
                // الجمل مرتبة من الأقدم (في الأعلى) إلى الأحدث (في الأسفل) بحد أقصى 3 جمل
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    let isNewest = (index == items.count - 1)
                    let rowOpacity = computeSentenceOpacity(index: index, total: items.count, isNewest: isNewest)

                    StyledSubtitleCardView(
                        item: item,
                        isNewest: isNewest,
                        preferences: preferences,
                        style: style,
                        onTapNameToken: onTapNameToken
                    )
                    .opacity(isFadingOut ? 0.08 : rowOpacity)
                    .scaleEffect(isNewest ? 1.0 : 0.96)
                    .transition(.asymmetric(
                        insertion: .move(edge: .bottom).combined(with: .opacity),
                        removal: .move(edge: .top).combined(with: .opacity)
                    ))
                }
            }
        }
        .animation(.spring(response: preferences.textMovementAnimationSpeed, dampingFraction: 0.85), value: items)
    }

    private func computeSentenceOpacity(index: Int, total: Int, isNewest: Bool) -> Double {
        if isNewest {
            return preferences.newestDialogueOpacity * style.textOpacity
        }
        let distanceFromBottom = total - 1 - index
        let decay = pow(preferences.olderDialogueOpacity, Double(distanceFromBottom))
        return max(0.22, min(1.0, decay))
    }
}

// MARK: - بطاقة الجملة المترجمة بتصميم القالب المتقدم (الخط، التدرج، الظل، الحدود، التوهج، الخامة، واسم الشخصية المستقل)

struct StyledSubtitleCardView: View {
    let item: TranslatedDialogueItem
    let isNewest: Bool
    let preferences: TranslationPreferences
    let style: SubtitleStyleTemplate
    let onTapNameToken: (TappableNameToken) -> Void

    var body: some View {
        VStack(alignment: speakerAlignment, spacing: 5) {
            // 1. اسم الشخصية فوق الحوار مباشرةً (إذا كان الخيار مفعلاً في الإعدادات والقالب، ولم يكن الاسم مخترعاً)
            if preferences.showSpeakerName && style.speakerStyle.showSpeakerName,
               let speakerAr = item.speakerArabic, !speakerAr.isEmpty,
               style.speakerStyle.placement != .inlineRight {
                speakerBadgeView(speakerAr: speakerAr)
            }

            // 2. نص الحوار العربي الكامل (يلتف إلى سطرين أو ثلاثة دون قص أو اختصار) + المؤثرات الصوتية بتنسيق مميز
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if preferences.showSpeakerName && style.speakerStyle.showSpeakerName,
                   let speakerAr = item.speakerArabic, !speakerAr.isEmpty,
                   style.speakerStyle.placement == .inlineRight {
                    speakerBadgeView(speakerAr: speakerAr)
                }

                VStack(alignment: style.textAlignmentRTL ? .leading : .trailing, spacing: 4) {
                    Text(item.translatedArabic)
                        .font(.custom(style.fontFamilyName, size: CGFloat(style.fontSize)))
                        .fontWeight(style.fontWeight.swiftUIWeight)
                        .tracking(CGFloat(style.letterSpacing))
                        .lineSpacing(CGFloat(max(style.lineSpacing, preferences.lineSpacingPoints)))
                        .multilineTextAlignment(style.textAlignmentRTL ? .center : .leading)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(dialogueForegroundStyle)
                        // تأثير الحدود والعمق ثلاثي الأبعاد والظل والتوهج
                        .shadow(
                            color: style.strokeColor.swiftUIColor,
                            radius: CGFloat(max(0.5, style.strokeWidth * 0.6)),
                            x: CGFloat(style.depth3DOffset),
                            y: CGFloat(style.depth3DOffset)
                        )
                        .shadow(
                            color: style.shadowColor.swiftUIColor,
                            radius: CGFloat(style.shadowRadius),
                            x: CGFloat(style.shadowOffsetX),
                            y: CGFloat(style.shadowOffsetY)
                        )
                        .shadow(
                            color: style.glowRadius > 0 ? style.glowColor.swiftUIColor.opacity(0.75) : .clear,
                            radius: CGFloat(style.glowRadius)
                        )

                    // المؤثرات الصوتية النصية مثل [يضحك] و[يصرخ] بتنسيق مختلف + أزرار الأسماء القابلة للضغط
                    if !item.translatedSoundEffects.isEmpty || (isNewest && !item.tappableNames.isEmpty) {
                        HStack(spacing: 6) {
                            ForEach(item.translatedSoundEffects, id: \.self) { effect in
                                Text(effect)
                                    .font(.system(size: CGFloat(max(12, style.fontSize - 5)), weight: .semibold))
                                    .italic()
                                    .foregroundColor(.yellow)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Color.yellow.opacity(0.16))
                                    .cornerRadius(6)
                            }

                            if isNewest {
                                ForEach(item.tappableNames) { token in
                                    Button {
                                        onTapNameToken(token)
                                    } label: {
                                        HStack(spacing: 3) {
                                            Image(systemName: "character.book.closed.fill")
                                                .font(.system(size: 10))
                                            Text(token.arabicDisplay)
                                                .font(.system(size: 11, weight: .semibold))
                                        }
                                        .foregroundColor(.white.opacity(0.85))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Color.white.opacity(0.14))
                                        .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, CGFloat(style.horizontalPadding))
            .padding(.vertical, CGFloat(style.verticalPadding))
            .background(subtitleBackgroundView)
            .clipShape(RoundedRectangle(cornerRadius: CGFloat(style.backgroundCornerRadius)))
            .overlay(
                RoundedRectangle(cornerRadius: CGFloat(style.backgroundCornerRadius))
                    .stroke(style.strokeColor.swiftUIColor.opacity(style.strokeWidth > 0 ? 0.55 : 0.0), lineWidth: CGFloat(style.strokeWidth))
            )
        }
    }

    private var speakerAlignment: HorizontalAlignment {
        switch style.speakerStyle.placement {
        case .aboveRight, .inlineRight:
            return .leading // في بيئة RTL: leading هو اليمين
        case .aboveCenter:
            return .center
        case .aboveLeft:
            return .trailing
        }
    }

    private var dialogueForegroundStyle: AnyShapeStyle {
        if style.useTextGradient {
            return AnyShapeStyle(
                LinearGradient(
                    colors: [style.textColor.swiftUIColor, style.secondaryGradientColor.swiftUIColor],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        } else {
            return AnyShapeStyle(style.textColor.swiftUIColor)
        }
    }

    @ViewBuilder
    private func speakerBadgeView(speakerAr: String) -> some View {
        let sp = style.speakerStyle
        Button {
            if let token = item.tappableNames.first(where: { $0.arabicDisplay == speakerAr }) {
                onTapNameToken(token)
            } else if let en = item.speakerEnglish {
                onTapNameToken(TappableNameToken(englishTerm: en, arabicDisplay: speakerAr, category: .character))
            }
        } label: {
            HStack(spacing: 5) {
                if !sp.iconSystemName.isEmpty {
                    Image(systemName: sp.iconSystemName)
                        .font(.system(size: CGFloat(max(11, sp.fontSize - 3))))
                }
                Text(speakerAr)
                    .font(.custom(sp.fontFamilyName, size: CGFloat(sp.fontSize)))
                    .fontWeight(sp.fontWeight.swiftUIWeight)
            }
            .foregroundColor(sp.textColor.swiftUIColor)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(sp.backgroundColor.swiftUIColor.opacity(sp.backgroundOpacity))
            .cornerRadius(CGFloat(sp.cornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: CGFloat(sp.cornerRadius))
                    .stroke(sp.strokeColor.swiftUIColor, lineWidth: CGFloat(sp.strokeWidth))
            )
            .shadow(color: sp.shadowColor.swiftUIColor, radius: CGFloat(sp.shadowRadius))
        }
        .buttonStyle(.plain)
        .environment(\.layoutDirection, sp.isRTL ? .rightToLeft : .leftToRight)
    }

    @ViewBuilder
    private var subtitleBackgroundView: some View {
        ZStack {
            style.backgroundColor.swiftUIColor.opacity(style.backgroundOpacity)

            switch style.textureStyle {
            case .solid:
                EmptyView()
            case .cinemaGrain:
                LinearGradient(
                    colors: [Color.white.opacity(0.06), Color.clear, Color.black.opacity(0.25)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            case .carbonMatte:
                LinearGradient(
                    colors: [Color.cyan.opacity(0.10), Color.black.opacity(0.35)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            case .velvetGlow:
                RadialGradient(
                    colors: [style.glowColor.swiftUIColor.opacity(0.18), Color.clear],
                    center: .center,
                    startRadius: 5,
                    endRadius: 160
                )
            case .goldMesh:
                LinearGradient(
                    colors: [Color.yellow.opacity(0.16), Color.clear, Color.yellow.opacity(0.08)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            case .customUserImage:
                if let data = style.customBackgroundImageData,
                   let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .opacity(style.backgroundOpacity)
                }
            }
        }
    }
}

/// بطاقة ترجمة العناصر غير الحوارية في الوضع الثاني (ملء شاشة اللعبة)
struct HUDTranslatedBadgeView: View {
    let block: TranslatedOverlayBlock
    let style: SubtitleStyleTemplate
    let onTapNameToken: (TappableNameToken) -> Void

    var body: some View {
        HStack(spacing: 6) {
            Text(block.translatedArabic)
                .font(.custom(style.fontFamilyName, size: CGFloat(max(13, style.fontSize - 4))))
                .fontWeight(.bold)
                .foregroundColor(badgeColor)
                .lineLimit(2)
                .multilineTextAlignment(.center)

            if let firstToken = block.tappableNames.first {
                Button {
                    onTapNameToken(firstToken)
                } label: {
                    Image(systemName: "pencil.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.8))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.black.opacity(0.84))
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(badgeColor.opacity(0.55), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.9), radius: 4)
    }

    private var badgeColor: Color {
        switch block.category {
        case .missionTitle, .missionDescription:
            return .yellow
        case .objective:
            return .white
        case .weapon:
            return .cyan
        case .vehicle:
            return .green
        case .phoneMessage, .notification:
            return .orange
        case .menu, .controlPrompt, .itemInfo, .dialogue:
            return style.textColor.swiftUIColor
        }
    }
}
