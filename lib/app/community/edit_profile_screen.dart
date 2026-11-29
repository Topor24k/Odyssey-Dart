import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../auth/validators.dart';
import '../../data/app_store.dart';
import '../../data/backend.dart';
import '../../data/models.dart';
import '../../theme/odyssey_theme.dart';
import '../../widgets/kit.dart';
import '../../widgets/photo.dart';
import '../../widgets/photo_adjust.dart';
import '../../widgets/ui.dart';
import '../shared/interactions.dart';
import 'address_screen.dart';

/// Your profile: photo, cover, name, where you're based, how you travel and
/// a line about you — plus your email and password. Saved to Supabase;
/// photos upload when you save.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _store = AppStore.instance;
  late final Person _before = _store.me;
  late final _name = TextEditingController(text: _before.name);
  late final _location = TextEditingController(text: _before.base);

  /// Your full address; only its city and province become public.
  late Address _address = _store.myAddress;
  late final _style = TextEditingController(text: _before.style);
  late final _bio = TextEditingController(text: _before.bio);
  late Photo? _avatar = _before.avatar;
  late Photo _cover = _before.cover;
  bool _saving = false;
  String? _nameError;

  @override
  void dispose() {
    _name.dispose();
    _location.dispose();
    _style.dispose();
    _bio.dispose();
    super.dispose();
  }

  bool get _dirty =>
      _name.text.trim() != _before.name ||
      _location.text.trim() != _before.base ||
      _address != _store.myAddress ||
      _style.text.trim() != _before.style ||
      _bio.text.trim() != _before.bio ||
      _avatar != _before.avatar ||
      _cover != _before.cover;

  Person get _preview => _before.copyWith(
    name: _name.text.trim().isEmpty ? _before.name : _name.text.trim(),
    avatar: _avatar,
    clearAvatar: _avatar == null,
    cover: _cover,
  );

  Future<void> _save() async {
    final name = _name.text.trim();
    final error = validateName(name);
    if (error != null) {
      setState(() => _nameError = error);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await _store.updateProfile(
        name: name,
        location: _location.text.trim(),
        address: _address != _store.myAddress ? _address : null,
        style: _style.text.trim().isEmpty ? 'Wayfarer' : _style.text.trim(),
        bio: _bio.text.trim(),
        avatar: _avatar,
        removeAvatar: _avatar == null,
        cover: _cover,
      );
      HapticFeedback.mediumImpact();
      navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Profile saved.')));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      messenger.showSnackBar(
        SnackBar(content: Text('Not saved. ${AuthService.explain(e)}')),
      );
    }
  }

  Future<Photo?> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1080,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.front,
      );
      if (file == null) return null;
      return Photo.picked(await file.readAsBytes());
    } on PlatformException {
      if (mounted) {
        toast(
          context,
          source == ImageSource.camera
              ? 'Couldn\'t open the camera.'
              : 'Couldn\'t open your photos.',
        );
      }
      return null;
    }
  }

  Future<void> _changeAvatar() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screen,
            0,
            AppSpace.screen,
            AppSpace.l,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Profile photo',
                style: OdysseyType.display(24, weight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpace.s),
              ListRow(
                icon: Icons.photo_library_outlined,
                title: 'Choose from your photos',
                subtitle: 'Pick one from your gallery',
                onTap: () => Navigator.of(sheet).pop('gallery'),
              ),
              ListRow(
                icon: Icons.photo_camera_outlined,
                title: 'Take a photo',
                subtitle: 'Use the camera',
                onTap: () => Navigator.of(sheet).pop('camera'),
              ),
              if (_avatar != null)
                ListRow(
                  icon: Icons.delete_outline_rounded,
                  title: 'Remove photo',
                  subtitle: 'Show your initials instead',
                  onTap: () => Navigator.of(sheet).pop('remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'remove') {
      setState(() => _avatar = null);
      return;
    }
    final photo = await _pick(
      choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
    );
    if (photo == null || !mounted) return;
    // Move and zoom it inside the circle before using it.
    final adjusted = await adjustPhoto(
      context,
      photo,
      circle: true,
      outputWidth: 720,
    );
    if (adjusted != null && mounted) setState(() => _avatar = adjusted);
  }

  Future<void> _changeCover() async {
    final picked = await showModalBottomSheet<Photo>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.screen,
            0,
            AppSpace.screen,
            AppSpace.l,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cover photo',
                style: OdysseyType.display(24, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'One of yours, or one of ours.',
                style: OdysseyType.sans(15, color: AppColors.muted),
              ),
              const SizedBox(height: AppSpace.m),
              CoverPicker(
                selected: _cover,
                picked: _cover.isPicked ? _cover : null,
                onChanged: (p) => Navigator.of(sheet).pop(p),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    // A photo from the phone gets framed to the cover's shape first.
    final framed = picked.isPicked
        ? await adjustPhoto(
            context,
            picked,
            circle: false,
            aspect: 390 / 172,
            outputWidth: 1600,
          )
        : picked;
    if (framed != null && mounted) setState(() => _cover = framed);
  }

  Future<bool> _confirmDiscard() => confirmAction(
    context,
    title: 'Discard your changes?',
    body: 'Your edits to your profile won\'t be saved.',
    action: 'Discard',
  );

  @override
  Widget build(BuildContext context) {
    final email = AuthService.email ?? '';
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscard()) navigator.pop();
      },
      child: Scaffold(
        body: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                person: _preview,
                onAvatar: _changeAvatar,
                onCover: _changeCover,
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                AppSpace.l,
                AppSpace.screen,
                0,
              ),
              sliver: SliverList.list(
                children: [
                  _Label('Profile'),
                  SoftField(
                    controller: _name,
                    label: 'Name',
                    hint: 'e.g. Juan Dela Cruz',
                    textCapitalization: TextCapitalization.words,
                    errorText: _nameError,
                    onChanged: (_) => setState(() => _nameError = null),
                  ),
                  const SizedBox(height: AppSpace.m),
                  _LocationField(
                    address: _address,
                    legacy: _location.text,
                    onTap: () async {
                      final picked = await pickAddress(context, _address);
                      if (picked != null && mounted) {
                        setState(() {
                          _address = picked;
                          _location.text = picked.publicLabel;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: AppSpace.m),
                  SoftField(
                    controller: _style,
                    label: 'How you travel',
                    hint: 'e.g. Island hopper, mountain hiker',
                    icon: Icons.explore_outlined,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpace.m),
                  SoftField(
                    controller: _bio,
                    label: 'About you',
                    hint: 'e.g. Chasing sunsets from Batanes to Siargao.',
                    minLines: 3,
                    maxLines: 5,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: AppSpace.l),
                  _Label('Account'),
                  AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.l,
                      vertical: 4,
                    ),
                    child: Column(
                      children: [
                        _AccountRow(
                          icon: Icons.mail_outline_rounded,
                          label: 'Email',
                          value: email,
                          onTap: () => _showSheet(_EmailSheet(current: email)),
                        ),
                        const Divider(height: 1),
                        _AccountRow(
                          icon: Icons.lock_outline_rounded,
                          label: 'Password',
                          value: 'Change',
                          onTap: () => _showSheet(const _PasswordSheet()),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: AppSpace.section),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomAction(
          child: AppButton(
            label: 'Save changes',
            loading: _saving,
            disabledLabel: 'No changes yet',
            onPressed: _dirty ? _save : null,
          ),
        ),
      ),
    );
  }

  Future<void> _showSheet(Widget sheet) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(child: sheet),
    ),
  );
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: AppSpace.s),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: OdysseyType.sans(
            13,
            color: AppColors.muted,
            weight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// The cover with your photo over its bottom edge; both are tappable.
class _Header extends StatelessWidget {
  const _Header({
    required this.person,
    required this.onAvatar,
    required this.onCover,
  });

  final Person person;
  final VoidCallback onAvatar;
  final VoidCallback onCover;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SizedBox(
      height: 172 + top + 52,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 172 + top,
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(AppRadius.hero),
              ),
              child: PhotoImage(person.cover),
            ),
          ),
          Positioned(
            left: 12,
            top: top + 8,
            child: RoundIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Back',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          Positioned(
            right: 12,
            top: top + 8,
            child: Material(
              color: AppColors.surface.withValues(alpha: 0.92),
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onCover,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: AppColors.foreground,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Change cover',
                        style: OdysseyType.sans(13, weight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: AppSpace.screen,
            bottom: 0,
            child: Semantics(
              button: true,
              label: 'Change profile photo',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: onAvatar,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Avatar(person, size: 104, border: AppColors.background),
                    Positioned(
                      right: 0,
                      bottom: 4,
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.background,
                            width: 3,
                          ),
                        ),
                        child: Icon(
                          Icons.photo_camera_rounded,
                          size: 17,
                          color: AppColors.onAccent,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Icon(icon, size: 20, color: AppColors.foreground),
              const SizedBox(width: AppSpace.m),
              Text(label, style: OdysseyType.sans(15, weight: FontWeight.w500)),
              const SizedBox(width: AppSpace.m),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: OdysseyType.sans(13, color: AppColors.muted),
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A titled sheet with a form and one action.
class _FormSheet extends StatelessWidget {
  const _FormSheet({
    required this.title,
    required this.body,
    required this.fields,
    required this.action,
    required this.busy,
    required this.onSubmit,
    this.error,
  });

  final String title;
  final String body;
  final List<Widget> fields;
  final String action;
  final bool busy;
  final VoidCallback onSubmit;
  final String? error;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        AppSpace.l,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: OdysseyType.display(24, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            body,
            style: OdysseyType.sans(15, color: AppColors.muted, height: 1.45),
          ),
          const SizedBox(height: AppSpace.m),
          for (final f in fields) ...[f, const SizedBox(height: AppSpace.m)],
          if (error != null) ...[
            Semantics(
              liveRegion: true,
              child: Text(
                error!,
                style: OdysseyType.sans(13, color: AppColors.danger),
              ),
            ),
            const SizedBox(height: AppSpace.m),
          ],
          AppButton(label: action, loading: busy, onPressed: onSubmit),
        ],
      ),
    );
  }
}

class _EmailSheet extends StatefulWidget {
  const _EmailSheet({required this.current});

  final String current;

  @override
  State<_EmailSheet> createState() => _EmailSheetState();
}

class _EmailSheetState extends State<_EmailSheet> {
  final _email = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final problem =
        validateEmail(email) ??
        (email.toLowerCase() == widget.current.toLowerCase()
            ? 'That\'s already your email.'
            : null);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await AuthService.changeEmail(email);
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Check $email and open the link to finish the change. Until then '
            'you log in with ${widget.current}.',
          ),
        ),
      );
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = AuthService.explain(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return _FormSheet(
      title: 'Change email',
      body: widget.current.isEmpty
          ? 'We\'ll send a link to confirm the new address.'
          : 'You log in with ${widget.current}. We\'ll send a link to '
                'confirm the new address.',
      fields: [
        SoftField(
          controller: _email,
          label: 'New email',
          hint: 'e.g. juan.delacruz@gmail.com',
          icon: Icons.mail_outline_rounded,
          textCapitalization: TextCapitalization.none,
        ),
      ],
      error: _error,
      action: 'Send confirmation link',
      busy: _busy,
      onSubmit: _submit,
    );
  }
}

class _PasswordSheet extends StatefulWidget {
  const _PasswordSheet();

  @override
  State<_PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<_PasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  bool _show = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final problem = _current.text.isEmpty
        ? 'Enter your current password.'
        : validateNewPassword(_next.text) ??
              (_next.text != _again.text
                  ? 'The new passwords don\'t match.'
                  : null);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await AuthService.changePassword(
        current: _current.text,
        next: _next.text,
      );
      HapticFeedback.mediumImpact();
      navigator.pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Password changed.')),
      );
    } on Object catch (e) {
      if (!mounted) return;
      final message = AuthService.explain(e);
      setState(() {
        _busy = false;
        _error = message.startsWith('That email and password')
            ? 'Your current password isn\'t right.'
            : message;
      });
    }
  }

  Widget _field(TextEditingController c, String label, List<String> hints) =>
      TextField(
        controller: c,
        obscureText: !_show,
        autofillHints: hints,
        enableSuggestions: false,
        autocorrect: false,
        style: OdysseyType.sans(15),
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: AppColors.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
            borderSide: BorderSide(color: AppColors.input),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
            borderSide: BorderSide(color: AppColors.input),
          ),
          suffixIcon: IconButton(
            tooltip: _show ? 'Hide passwords' : 'Show passwords',
            icon: Icon(
              _show ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            ),
            onPressed: () => setState(() => _show = !_show),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AutofillGroup(
      child: _FormSheet(
        title: 'Change password',
        body: 'For your security, enter your current password first.',
        fields: [
          _field(_current, 'Current password', const [AutofillHints.password]),
          _field(_next, 'New password (8+ characters)', const [
            AutofillHints.newPassword,
          ]),
          _field(_again, 'New password again', const [
            AutofillHints.newPassword,
          ]),
        ],
        error: _error,
        action: 'Change password',
        busy: _busy,
        onSubmit: _submit,
      ),
    );
  }
}

/// The location row: your public city and province, with the private rest
/// beneath. Opens the step-by-step picker.
class _LocationField extends StatelessWidget {
  const _LocationField({
    required this.address,
    required this.legacy,
    required this.onTap,
  });

  final Address address;

  /// A location typed before addresses were added, if any.
  final String legacy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final empty = address.isEmpty;
    final title = empty
        ? (legacy.isEmpty ? 'Add your location' : legacy)
        : address.publicLabel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Text(
            'Location',
            style: OdysseyType.sans(
              13,
              color: AppColors.muted,
              weight: FontWeight.w600,
            ),
          ),
        ),
        Material(
          color: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.input),
            side: BorderSide(color: AppColors.input),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.input),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Icon(Icons.place_outlined, color: AppColors.muted, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: OdysseyType.sans(
                            15,
                            color: empty && legacy.isEmpty
                                ? AppColors.muted
                                : AppColors.foreground,
                          ),
                        ),
                        Text(
                          empty
                              ? 'Region, province, city, barangay, street'
                              : address.fullLabel,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: OdysseyType.sans(12, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
