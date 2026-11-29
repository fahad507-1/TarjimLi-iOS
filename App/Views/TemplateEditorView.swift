// SPDX-License-Identifier: AGPL-3.0-only
// TemplateEditorView.swift
// ترجم لي (TARJIM LI) - محرر مظهر الترجمة والقوالب المتقدمة المتكامل (القسم 12 بالكامل)

import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// المحرر المتكامل لمظهر الترجمة والقوالب المتقدمة (القسم 12)
struct TemplateEditorView: View {
    @ObservedObject var templateManager = SubtitleTemplateManager.shared
    @ObservedObject var translationEngine = TranslationEngine.shared

    @State private var selectedModeForEditing: StreamDisplayMode = .normalSplit
    @State private var draftStyle: SubtitleStyleTemplate = SubtitleTemplateManager.cinematicPreset
    @State private var baselineBeforeEditStyle: SubtitleStyleTemplate = SubtitleTemplateManager.cinematicPreset
    @State private var showBeforeAfterComparison: Bool = false
    @State private var activeEditorSection: EditorTab = .presets
    @State private var newTemplateNameInput: String = ""
    @State private var showCreateTemplateAlert: Bool = false
    @State private var showApplyToAllModesConfirmation: Bool = false
    @State private var showFontFileImporter: Bool = false
    @State private var selectedPreviewSceneIndex: Int = 0
    @State private var customPreviewGameUIImage: UIImage?
    @State private var previewPhotoPickerItem: PhotosPickerItem?
    @State private var backgroundTexturePhotoItem: PhotosPickerItem?
    @State private var exportedPNGShareURL: URL?
    @State private var feedbackBannerMessage: String?

    enum EditorTab: String, CaseIterable, Identifiable {
        case presets = "القوالب"
        case typography = "الخطوط"
        case colorsEffects = "الألوان والتأثيرات"
        case speaker = "اسم الشخصية"
        case layoutBackground = "الموضع والخلفية"

        var id: String { rawValue }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 1. اختيار الوضع المراد تخصيصه + شريط التراجع والإعادة ومقارنة قبل/بعد
                modeAndUndoToolbar

                // 2. شاشة المعاينة الحية المباشرة مع إمكانية سحب النص باليد وتجربته على صورة لعبة
                liveInteractivePreviewCanvas

                // 3. شريط أدوات المعاينة (اختيار صورة لعبة، تصميم عشوائي، مقارنة قبل/بعد، تصدير PNG، تطبيق على جميع الأوضاع)
                previewActionButtonsRow

                if let banner = feedbackBannerMessage {
                    Text(banner)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.black)
                        .padding(10)
                        .frame(maxWidth: .infinity)
                        .background(Color.yellow)
                        .cornerRadius(10)
                }

                // 4. تبويبات المحرر المتقدم
                editorTabsPicker

                // 5. محتوى التبويب النشط
                Group {
                    switch activeEditorSection {
                    case .presets:
                        presetsAndManagementSection
                    case .typography:
                        typographyAndFontsSection
                    case .colorsEffects:
                        colorsAndVisualEffectsSection
                    case .speaker:
                        speakerIndependentCustomizationSection
                    case .layoutBackground:
                        positionAndBackgroundTexturesSection
                    }
                }
                .padding(16)
                .background(Color.white.opacity(0.05))
                .cornerRadius(16)
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.1), lineWidth: 1))
            }
            .padding(16)
        }
        .background(Color.black.ignoresSafeArea())
        .navigationTitle("مظهر الترجمة والقوالب")
        .navigationBarTitleDisplayMode(.inline)
        .environment(\.layoutDirection, .rightToLeft)
        .onAppear {
            loadModeStyle(selectedModeForEditing)
        }
        .alert("إنشاء قالب مخصص جديد", isPresented: $showCreateTemplateAlert) {
            TextField("اسم القالب (مثال: قالبي السينمائي)", text: $newTemplateNameInput)
            Button("إنشاء وحفظ") {
                let created = templateManager.createNewTemplate(name: newTemplateNameInput, baseOn: draftStyle)
                draftStyle = created
                templateManager.updateStyle(created, for: selectedModeForEditing)
                showFeedback("تم إنشاء القالب «\(created.nameArabic)» وحفظه.")
                newTemplateNameInput = ""
            }
            Button("إلغاء", role: .cancel) { newTemplateNameInput = "" }
        }
        .confirmationDialog(
            "هل تريد تطبيق هذا المظهر على جميع أوضاع العرض الثلاثة (الوضع العادي، ملء شاشة اللعبة، ملء شاشة الحوارات)؟",
            isPresented: $showApplyToAllModesConfirmation,
            titleVisibility: .visible
        ) {
            Button("تأكيد التطبيق على جميع الأوضاع", role: .destructive) {
                templateManager.applyStyleToAllDisplayModes(draftStyle)
                showFeedback("تم تطبيق المظهر الحالي على جميع أوضاع العرض الثلاثة بنجاح.")
            }
            Button("إلغاء", role: .cancel) {}
        }
        .fileImporter(
            isPresented: $showFontFileImporter,
            allowedContentTypes: [UTType.font, UTType(filenameExtension: "ttf") ?? .data, UTType(filenameExtension: "otf") ?? .data],
            allowsMultipleSelection: false
        ) { result in
            if case let .success(urls) = result, let firstURL = urls.first {
                let importRes = templateManager.importUserFontSafely(from: firstURL)
                if let psName = importRes.fontName {
                    commitDraftChange { $0.fontFamilyName = psName }
                }
                showFeedback(importRes.messageArabic)
            }
        }
        .onChange(of: previewPhotoPickerItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let uiImg = UIImage(data: data) {
                    customPreviewGameUIImage = uiImg
                }
            }
        }
        .onChange(of: backgroundTexturePhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self) {
                    commitDraftChange {
                        $0.customBackgroundImageData = data
                        $0.textureStyle = .customUserImage
                    }
                }
            }
        }
    }

    // MARK: - 1. شريط اختيار الوضع والتراجع والإعادة (Undo / Redo)

    private var modeAndUndoToolbar: some View {
        VStack(spacing: 10) {
            HStack {
                Text("تخصيص إعدادات وضع:")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.gray)
                Spacer()
                Picker("وضع العرض", selection: $selectedModeForEditing) {
                    ForEach(StreamDisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: selectedModeForEditing) { _, newMode in
                    loadModeStyle(newMode)
                }
            }

            HStack(spacing: 12) {
                Button {
                    if let undone = templateManager.undo(for: selectedModeForEditing) {
                        draftStyle = undone
                        showFeedback("تم التراجع عن آخر تعديل.")
                    }
                } label: {
                    Label("تراجع", systemImage: "arrow.uturn.backward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(templateManager.canUndo ? .yellow : .gray)
                }
                .disabled(!templateManager.canUndo)

                Button {
                    if let redone = templateManager.redo(for: selectedModeForEditing) {
                        draftStyle = redone
                        showFeedback("تمت إعادة التعديل.")
                    }
                } label: {
                    Label("إعادة", systemImage: "arrow.uturn.forward")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(templateManager.canRedo ? .yellow : .gray)
                }
                .disabled(!templateManager.canRedo)

                Spacer()

                Toggle(isOn: $showBeforeAfterComparison) {
                    Text("مقارنة قبل/بعد")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.yellow)
                }
                .toggleStyle(.button)
                .tint(.yellow)
            }
        }
    }

    // MARK: - 2. المعاينة الحية المباشرة مع دعم السحب باليد (Drag to Position)

    private var liveInteractivePreviewCanvas: some View {
        let styleToRender = showBeforeAfterComparison ? baselineBeforeEditStyle : draftStyle
        let sampleDialogue = TranslatedDialogueItem(
            sourceEnglish: "Arthur Morgan: Right, let's ride to Saint Denis right now before Gold Lion guards spot us.",
            translatedArabic: "حسناً، لننطلق إلى Saint Denis الآن قبل أن يرصدنا حراس غولد ليون.",
            speakerArabic: "آرثر مورغان",
            speakerEnglish: "Arthur Morgan",
            translatedSoundEffects: ["[يتنهد]"],
            tappableNames: [
                TappableNameToken(englishTerm: "Gold Lion", arabicDisplay: "غولد ليون", category: .companyOrBrand),
                TappableNameToken(englishTerm: "Saint Denis", arabicDisplay: "Saint Denis", category: .placeOrStreet)
            ],
            tone: .urgent,
            isPartialProgressive: false
        )

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(showBeforeAfterComparison ? "المعاينة الحية: (قبل التعديل)" : "المعاينة الحية المباشرة (اسحب الترجمة لتحريك موضعها)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(showBeforeAfterComparison ? .orange : .gray)
                Spacer()
                if draftStyle.normalizedOffsetX != 0 || draftStyle.normalizedOffsetY != 0 {
                    Button("توسيط الموضع") {
                        commitDraftChange {
                            $0.normalizedOffsetX = 0
                            $0.normalizedOffsetY = 0
                        }
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.yellow)
                }
            }

            ZStack {
                // خلفية صورة اللعبة في المعاينة (صورة يختارها المستخدم أو عينة مرخصة مدمجة)
                if let customImage = customPreviewGameUIImage {
                    Image(uiImage: customImage)
                        .resizable()
                        .aspectRatio(16.0 / 9.0, contentMode: .fit)
                } else {
                    let scene = PS5ProtocolEngine.interactiveTestScenes[selectedPreviewSceneIndex % PS5ProtocolEngine.interactiveTestScenes.count]
                    if let pb = InteractiveGameFrameRenderer.render1080pFrame(scene: scene, tick: 4),
                       let cg = InteractiveGameFrameRenderer.makeCGImage(from: pb) {
                        Image(decorative: cg, scale: 1.0)
                            .resizable()
                            .aspectRatio(16.0 / 9.0, contentMode: .fit)
                    } else {
                        Color.black
                    }
                }

                // عنصر الترجمة القابل للسحب مباشرة داخل المعاينة
                VStack {
                    Spacer()
                    StyledSubtitleCardView(
                        item: sampleDialogue,
                        isNewest: true,
                        preferences: translationEngine.preferences,
                        style: styleToRender,
                        onTapNameToken: { _ in }
                    )
                    .offset(
                        x: CGFloat(styleToRender.normalizedOffsetX * 110),
                        y: CGFloat(styleToRender.normalizedOffsetY * 80)
                    )
                    .gesture(
                        DragGesture()
                            .onChanged { value in
                                guard !showBeforeAfterComparison else { return }
                                draftStyle.normalizedOffsetX = max(-1.0, min(1.0, Double(value.translation.width / 110.0)))
                                draftStyle.normalizedOffsetY = max(-1.0, min(1.0, Double(value.translation.height / 80.0)))
                            }
                            .onEnded { _ in
                                templateManager.updateStyle(draftStyle, for: selectedModeForEditing)
                            }
                    )
                    .padding(.bottom, 12)
                }
            }
            .frame(height: 225)
            .frame(maxWidth: .infinity)
            .background(Color.black)
            .cornerRadius(16)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.18), lineWidth: 1))
            .clipped()
        }
    }

    // MARK: - 3. أزرار التحكم بالمعاينة (صورة لعبة، عينة، عشوائي، تصدير PNG، تطبيق على الكل)

    private var previewActionButtonsRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                PhotosPicker(selection: $previewPhotoPickerItem, matching: .images) {
                    Label("صورة لعبة من جهازك", systemImage: "photo.on.rectangle")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.12))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }

                Button {
                    customPreviewGameUIImage = nil
                    selectedPreviewSceneIndex = (selectedPreviewSceneIndex + 1) % PS5ProtocolEngine.interactiveTestScenes.count
                } label: {
                    Label("تغيير عينة المشهد", systemImage: "film")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.12))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }

                Button {
                    let randomized = templateManager.generateRandomDesign(basedOn: draftStyle)
                    commitDraftChange { $0 = randomized }
                    showFeedback("تم تطبيق تصميم عشوائي متناسق.")
                } label: {
                    Label("تصميم عشوائي", systemImage: "dice.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.yellow.opacity(0.2))
                        .foregroundColor(.yellow)
                        .cornerRadius(10)
                }

                Button {
                    exportTemplatePreviewAsPNG()
                } label: {
                    Label("تصدير صورة PNG", systemImage: "square.and.arrow.up")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.12))
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }

                if let pngURL = exportedPNGShareURL {
                    ShareLink(item: pngURL) {
                        Label("مشاركة PNG", systemImage: "paperplane.fill")
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.green.opacity(0.25))
                            .foregroundColor(.green)
                            .cornerRadius(10)
                    }
                }

                Button {
                    showApplyToAllModesConfirmation = true
                } label: {
                    Label("تطبيق على جميع الأوضاع", systemImage: "square.stack.3d.up.fill")
                        .font(.system(size: 12, weight: .bold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.yellow)
                        .foregroundColor(.black)
                        .cornerRadius(10)
                }
            }
        }
    }

    private var editorTabsPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(EditorTab.allCases) { tab in
                    let active = (activeEditorSection == tab)
                    Button {
                        activeEditorSection = tab
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 13, weight: active ? .bold : .medium))
                            .foregroundColor(active ? .black : .white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background(active ? Color.yellow : Color.white.opacity(0.08))
                            .cornerRadius(10)
                    }
                }
            }
        }
    }

    // MARK: - التبويب 1: القوالب الجاهزة وإدارتها وحمايتها وقفل Face ID

    private var presetsAndManagementSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("القوالب الجاهزة والمخصصة")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Button {
                    showCreateTemplateAlert = true
                } label: {
                    Label("قالب جديد", systemImage: "plus.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.yellow)
                }
            }

            ForEach(templateManager.templates) { tpl in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(tpl.nameArabic)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                                if tpl.isDefaultTemplate {
                                    Text("الافتراضي")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.yellow)
                                        .cornerRadius(5)
                                }
                                if tpl.isBuiltInPrimaryProtected || tpl.isProtectedFromAccidentalEdits {
                                    Image(systemName: "shield.lock.fill")
                                        .foregroundColor(.orange)
                                        .font(.system(size: 12))
                                }
                                if tpl.isLockedWithFaceID {
                                    Image(systemName: "faceid")
                                        .foregroundColor(.green)
                                        .font(.system(size: 13))
                                }
                            }
                            Text("الفئة: \(tpl.categoryTag) • الخط: \(tpl.fontFamilyName) • الحجم: \(Int(tpl.fontSize))")
                                .font(.system(size: 12))
                                .foregroundColor(.gray)
                        }
                        Spacer()
                        Button("تفعيل") {
                            Task { await selectTemplateWithFaceIDCheck(tpl) }
                        }
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.yellow)
                        .cornerRadius(8)
                    }

                    // أزرار إدارة القالب: حفظ، نسخ، افتراضي، حماية، قفل Face ID، حذف
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Button("حفظ التعديلات عليه") {
                                var updated = draftStyle
                                updated.id = tpl.id
                                updated.nameArabic = tpl.nameArabic
                                let res = templateManager.saveOrUpdateTemplate(updated)
                                showFeedback(res.messageArabic)
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.1))
                            .foregroundColor(.white)
                            .cornerRadius(7)

                            Button("نسخ القالب") {
                                let copy = templateManager.duplicateTemplate(tpl)
                                showFeedback("تم نسخ القالب باسم «\(copy.nameArabic)».")
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.1))
                            .foregroundColor(.white)
                            .cornerRadius(7)

                            Button("تحديد كافتراضي") {
                                templateManager.setDefaultTemplate(id: tpl.id)
                                showFeedback("تم تعيين «\(tpl.nameArabic)» كقالب افتراضي.")
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.1))
                            .foregroundColor(.white)
                            .cornerRadius(7)

                            Button(tpl.isProtectedFromAccidentalEdits ? "إلغاء الحماية" : "حماية من التعديل") {
                                templateManager.toggleProtection(id: tpl.id)
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.orange.opacity(0.18))
                            .foregroundColor(.orange)
                            .cornerRadius(7)

                            Button(tpl.isLockedWithFaceID ? "إلغاء قفل Face ID" : "قفل بـ Face ID") {
                                Task {
                                    let res = await templateManager.toggleFaceIDLock(id: tpl.id)
                                    showFeedback(res.messageArabic)
                                }
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.green.opacity(0.18))
                            .foregroundColor(.green)
                            .cornerRadius(7)

                            if !tpl.isBuiltInPrimaryProtected {
                                Button("حذف") {
                                    let res = templateManager.deleteTemplate(id: tpl.id)
                                    showFeedback(res.messageArabic)
                                }
                                .font(.system(size: 11, weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.red.opacity(0.2))
                                .foregroundColor(.red)
                                .cornerRadius(7)
                            }
                        }
                    }
                }
                .padding(12)
                .background(Color.white.opacity(0.06))
                .cornerRadius(12)
            }

            Button {
                templateManager.restoreBuiltInDefaults()
                loadModeStyle(selectedModeForEditing)
                showFeedback("تمت استعادة جميع القوالب الافتراضية الأصلية.")
            } label: {
                Label("استعادة القالب الافتراضي الأصلي", systemImage: "arrow.counterclockwise")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.orange)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Color.orange.opacity(0.14))
                    .cornerRadius(10)
            }
        }
    }

    // MARK: - التبويب 2: الخطوط والأوزان والمسافات واستيراد خط المستخدم / خط ثمانية

    private var typographyAndFontsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("الخطوط والأوزان والمسافات")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            Picker("نوع الخط العربي", selection: Binding(
                get: { draftStyle.fontFamilyName },
                set: { val in commitDraftChange { $0.fontFamilyName = val } }
            )) {
                ForEach(templateManager.availableFonts) { fontOpt in
                    Text(fontOpt.displayNameArabic).tag(fontOpt.postScriptName)
                }
            }
            .pickerStyle(.menu)
            .tint(.yellow)

            // استيراد خط من ملفات المستخدم بأمان (بما في ذلك خط ثمانية الرسمي من font.thmanyah.com)
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    showFontFileImporter = true
                } label: {
                    Label("إضافة خط عربي من ملفات جهازك (.ttf / .otf)", systemImage: "doc.badge.plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(Color.yellow)
                        .cornerRadius(10)
                }
                Text("ملاحظة قانونية حول خط ثمانية: التزاماً بشروط رخصة شركة ثمانية التي تمنع إعادة توزيع ملفات الخط الخام خارج موقعها، يمكنك تنزيل خط ثمانية مجاناً من font.thmanyah.com ثم اختياره بالزر أعلاه ليعمل بكامل أوزانه داخل التطبيق.")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
            }

            Picker("سماكة ووزن الخط", selection: Binding(
                get: { draftStyle.fontWeight },
                set: { val in commitDraftChange { $0.fontWeight = val } }
            )) {
                ForEach(TemplateFontWeight.allCases) { w in
                    Text(w.rawValue).tag(w)
                }
            }
            .pickerStyle(.segmented)

            sliderRow(title: "حجم النص", value: Binding(
                get: { draftStyle.fontSize },
                set: { val in commitDraftChange { $0.fontSize = val } }
            ), range: 14...34, unit: "pt")

            sliderRow(title: "المسافة بين الحروف", value: Binding(
                get: { draftStyle.letterSpacing },
                set: { val in commitDraftChange { $0.letterSpacing = val } }
            ), range: -1.5...6.0, unit: "pt")

            sliderRow(title: "المسافة بين الأسطر", value: Binding(
                get: { draftStyle.lineSpacing },
                set: { val in commitDraftChange { $0.lineSpacing = val } }
            ), range: 0...18, unit: "pt")
        }
    }

    // MARK: - التبويب 3: الألوان والتدرجات والظلال والحدود والتوهج والعمق

    private var colorsAndVisualEffectsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("الألوان والتدرجات والمؤثرات البصرية")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            ColorPicker("لون نص الحوار الأساسي", selection: Binding(
                get: { draftStyle.textColor.swiftUIColor },
                set: { col in commitDraftChange { $0.textColor = CodableRGBA(col) } }
            ))
            .foregroundColor(.white)

            Toggle("تفعيل التدرج اللوني للنص", isOn: Binding(
                get: { draftStyle.useTextGradient },
                set: { val in commitDraftChange { $0.useTextGradient = val } }
            ))
            .tint(.yellow)
            .foregroundColor(.white)

            if draftStyle.useTextGradient {
                ColorPicker("اللون الثاني للتدرج", selection: Binding(
                    get: { draftStyle.secondaryGradientColor.swiftUIColor },
                    set: { col in commitDraftChange { $0.secondaryGradientColor = CodableRGBA(col) } }
                ))
                .foregroundColor(.white)
            }

            sliderRow(title: "شفافية النص", value: Binding(
                get: { draftStyle.textOpacity },
                set: { val in commitDraftChange { $0.textOpacity = val } }
            ), range: 0.2...1.0, unit: "")

            Divider().background(Color.white.opacity(0.2))

            ColorPicker("لون حدود النص (Stroke)", selection: Binding(
                get: { draftStyle.strokeColor.swiftUIColor },
                set: { col in commitDraftChange { $0.strokeColor = CodableRGBA(col) } }
            ))
            .foregroundColor(.white)

            sliderRow(title: "سماكة حدود النص", value: Binding(
                get: { draftStyle.strokeWidth },
                set: { val in commitDraftChange { $0.strokeWidth = val } }
            ), range: 0...4.0, unit: "pt")

            ColorPicker("لون الظل", selection: Binding(
                get: { draftStyle.shadowColor.swiftUIColor },
                set: { col in commitDraftChange { $0.shadowColor = CodableRGBA(col) } }
            ))
            .foregroundColor(.white)

            sliderRow(title: "انتشار الظل (Shadow Radius)", value: Binding(
                get: { draftStyle.shadowRadius },
                set: { val in commitDraftChange { $0.shadowRadius = val } }
            ), range: 0...16, unit: "pt")

            sliderRow(title: "العمق ثلاثي الأبعاد (3D Depth)", value: Binding(
                get: { draftStyle.depth3DOffset },
                set: { val in commitDraftChange { $0.depth3DOffset = val } }
            ), range: 0...5.0, unit: "pt")

            ColorPicker("لون التوهج (Glow)", selection: Binding(
                get: { draftStyle.glowColor.swiftUIColor },
                set: { col in commitDraftChange { $0.glowColor = CodableRGBA(col) } }
            ))
            .foregroundColor(.white)

            sliderRow(title: "شدة التوهج البصري", value: Binding(
                get: { draftStyle.glowRadius },
                set: { val in commitDraftChange { $0.glowRadius = val } }
            ), range: 0...15.0, unit: "pt")
        }
    }

    // MARK: - التبويب 4: تخصيص اسم الشخصية بشكل مستقل تماماً عن الحوار

    private var speakerIndependentCustomizationSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("تخصيص اسم الشخصية (مستقل عن الحوار)")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            Toggle("إظهار اسم الشخصية فوق الحوار", isOn: Binding(
                get: { draftStyle.speakerStyle.showSpeakerName },
                set: { val in commitDraftChange { $0.speakerStyle.showSpeakerName = val } }
            ))
            .tint(.yellow)
            .foregroundColor(.white)

            Picker("خط اسم الشخصية المستقل", selection: Binding(
                get: { draftStyle.speakerStyle.fontFamilyName },
                set: { val in commitDraftChange { $0.speakerStyle.fontFamilyName = val } }
            )) {
                ForEach(templateManager.availableFonts) { f in
                    Text(f.displayNameArabic).tag(f.postScriptName)
                }
            }
            .pickerStyle(.menu)
            .tint(.yellow)

            sliderRow(title: "حجم اسم الشخصية", value: Binding(
                get: { draftStyle.speakerStyle.fontSize },
                set: { val in commitDraftChange { $0.speakerStyle.fontSize = val } }
            ), range: 12...26, unit: "pt")

            ColorPicker("لون اسم الشخصية", selection: Binding(
                get: { draftStyle.speakerStyle.textColor.swiftUIColor },
                set: { col in commitDraftChange { $0.speakerStyle.textColor = CodableRGBA(col) } }
            ))
            .foregroundColor(.white)

            ColorPicker("لون خلفية اسم الشخصية", selection: Binding(
                get: { draftStyle.speakerStyle.backgroundColor.swiftUIColor },
                set: { col in commitDraftChange { $0.speakerStyle.backgroundColor = CodableRGBA(col) } }
            ))
            .foregroundColor(.white)

            sliderRow(title: "شفافية خلفية الاسم", value: Binding(
                get: { draftStyle.speakerStyle.backgroundOpacity },
                set: { val in commitDraftChange { $0.speakerStyle.backgroundOpacity = val } }
            ), range: 0.0...1.0, unit: "")

            sliderRow(title: "ظل وحدود اسم الشخصية", value: Binding(
                get: { draftStyle.speakerStyle.shadowRadius },
                set: { val in commitDraftChange { $0.speakerStyle.shadowRadius = val } }
            ), range: 0...10, unit: "pt")

            Picker("موضع اسم الشخصية", selection: Binding(
                get: { draftStyle.speakerStyle.placement },
                set: { val in commitDraftChange { $0.speakerStyle.placement = val } }
            )) {
                ForEach(SpeakerNamePlacement.allCases) { p in
                    Text(p.rawValue).tag(p)
                }
            }
            .pickerStyle(.menu)
            .tint(.yellow)

            Toggle("اتجاه اسم الشخصية من اليمين لليسار (RTL)", isOn: Binding(
                get: { draftStyle.speakerStyle.isRTL },
                set: { val in commitDraftChange { $0.speakerStyle.isRTL = val } }
            ))
            .tint(.yellow)
            .foregroundColor(.white)

            Picker("أيقونة بجانب اسم الشخصية", selection: Binding(
                get: { draftStyle.speakerStyle.iconSystemName },
                set: { val in commitDraftChange { $0.speakerStyle.iconSystemName = val } }
            )) {
                Text("بدون أيقونة").tag("")
                Text("شخصية").tag("person.crop.circle.fill")
                Text("تاج").tag("crown.fill")
                Text("يد تحكم").tag("gamecontroller.fill")
                Text("سينما").tag("film.fill")
                Text("بريق").tag("sparkles")
                Text("درع").tag("shield.fill")
            }
            .pickerStyle(.menu)
            .tint(.yellow)
        }
    }

    // MARK: - التبويب 5: الخلفية والخامات والموضع والهوامش

    private var positionAndBackgroundTexturesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("الخلفية والخامات والموضع والهوامش")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)

            ColorPicker("لون خلفية النص", selection: Binding(
                get: { draftStyle.backgroundColor.swiftUIColor },
                set: { col in commitDraftChange { $0.backgroundColor = CodableRGBA(col) } }
            ))
            .foregroundColor(.white)

            sliderRow(title: "شفافية خلفية النص", value: Binding(
                get: { draftStyle.backgroundOpacity },
                set: { val in commitDraftChange { $0.backgroundOpacity = val } }
            ), range: 0.0...1.0, unit: "")

            sliderRow(title: "استدارة زوايا الخلفية", value: Binding(
                get: { draftStyle.backgroundCornerRadius },
                set: { val in commitDraftChange { $0.backgroundCornerRadius = val } }
            ), range: 0...28, unit: "pt")

            Picker("خامة خلفية النص (Texture)", selection: Binding(
                get: { draftStyle.textureStyle },
                set: { val in commitDraftChange { $0.textureStyle = val } }
            )) {
                ForEach(BackgroundTextureStyle.allCases) { tex in
                    Text(tex.rawValue).tag(tex)
                }
            }
            .pickerStyle(.menu)
            .tint(.yellow)

            PhotosPicker(selection: $backgroundTexturePhotoItem, matching: .images) {
                Label("اختيار صورة خامة مخصصة لخلفية النص", systemImage: "photo.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.yellow)
            }

            Divider().background(Color.white.opacity(0.2))

            Toggle("محاذاة واتجاه النص العربي (RTL)", isOn: Binding(
                get: { draftStyle.textAlignmentRTL },
                set: { val in commitDraftChange { $0.textAlignmentRTL = val } }
            ))
            .tint(.yellow)
            .foregroundColor(.white)

            sliderRow(title: "المسافة الداخلية الأفقية (Padding X)", value: Binding(
                get: { draftStyle.horizontalPadding },
                set: { val in commitDraftChange { $0.horizontalPadding = val } }
            ), range: 6...36, unit: "pt")

            sliderRow(title: "المسافة الداخلية الرأسية (Padding Y)", value: Binding(
                get: { draftStyle.verticalPadding },
                set: { val in commitDraftChange { $0.verticalPadding = val } }
            ), range: 4...26, unit: "pt")

            sliderRow(title: "الهامش الخارجي الأفقي", value: Binding(
                get: { draftStyle.outerMarginHorizontal },
                set: { val in commitDraftChange { $0.outerMarginHorizontal = val } }
            ), range: 4...44, unit: "pt")

            sliderRow(title: "الهامش الخارجي الرأسي", value: Binding(
                get: { draftStyle.outerMarginVertical },
                set: { val in commitDraftChange { $0.outerMarginVertical = val } }
            ), range: 4...48, unit: "pt")
        }
    }

    // MARK: - دوال مساعدة للمحرر وتصدير PNG والتحقق عبر Face ID

    private func loadModeStyle(_ mode: StreamDisplayMode) {
        let current = templateManager.activeStyle(for: mode)
        draftStyle = current
        baselineBeforeEditStyle = current
    }

    private func commitDraftChange(_ mutation: (inout SubtitleStyleTemplate) -> Void) {
        mutation(&draftStyle)
        templateManager.updateStyle(draftStyle, for: selectedModeForEditing)
    }

    private func selectTemplateWithFaceIDCheck(_ tpl: SubtitleStyleTemplate) async {
        if tpl.isLockedWithFaceID {
            let auth = await BiometricAuthService.shared.authenticate(
                reason: "هذا القالب مقفل بـ Face ID. يرجى التحقق لتفعيله أو تعديله."
            )
            guard auth.success else {
                showFeedback(auth.errorMessage ?? "تعذر فتح القالب المقفل بـ Face ID.")
                return
            }
        }
        baselineBeforeEditStyle = draftStyle
        draftStyle = tpl
        templateManager.updateStyle(tpl, for: selectedModeForEditing)
        showFeedback("تم تفعيل القالب «\(tpl.nameArabic)» لوضع «\(selectedModeForEditing.rawValue)».")
    }

    private func exportTemplatePreviewAsPNG() {
        let renderer = ImageRenderer(
            content: liveInteractivePreviewCanvas
                .frame(width: 600, height: 260)
                .padding(12)
                .background(Color.black)
                .environment(\.layoutDirection, .rightToLeft)
        )
        renderer.scale = 2.0
        guard let uiImage = renderer.uiImage,
              let pngData = uiImage.pngData() else {
            showFeedback("تعذر إنشاء صورة PNG للمعاينة.")
            return
        }
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("TarjimLi_Template_\(Int(Date().timeIntervalSince1970)).png")
        do {
            try pngData.write(to: tempURL, options: .atomic)
            exportedPNGShareURL = tempURL
            showFeedback("تم تصدير صورة PNG للقالب بنجاح. اضغط على «مشاركة PNG» لحفظها أو مشاركتها.")
        } catch {
            showFeedback("فشل حفظ ملف PNG: \(error.localizedDescription)")
        }
    }

    private func showFeedback(_ text: String) {
        feedbackBannerMessage = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
            if feedbackBannerMessage == text {
                feedbackBannerMessage = nil
            }
        }
    }

    @ViewBuilder
    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.white)
                Spacer()
                Text(String(format: "%.1f %@", value.wrappedValue, unit))
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.yellow)
            }
            Slider(value: value, in: range)
                .tint(.yellow)
        }
    }
}
