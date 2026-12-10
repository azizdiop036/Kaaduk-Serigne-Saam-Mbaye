import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/url_validation.dart';
import '../../../providers/admin_provider.dart';
import '../../../providers/content_settings_provider.dart';
import 'settings_common.dart';

class SettingsContactScreen extends ConsumerStatefulWidget {
  const SettingsContactScreen({super.key});

  @override
  ConsumerState<SettingsContactScreen> createState() =>
      _SettingsContactScreenState();
}

class _SettingsContactScreenState extends ConsumerState<SettingsContactScreen> {
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _locationController = TextEditingController();
  final _quickLinkImageController = TextEditingController();
  final _quickLinkUrlController = TextEditingController();
  final _quickLinkLabelController = TextEditingController();
  final _emailImageController = TextEditingController();
  final _emailLinkController = TextEditingController();
  bool _contactInitialized = false;
  bool _quickLinkInitialized = false;
  bool _emailLinkInitialized = false;
  String? _quickLinkUrlError;
  String? _emailLinkError;

  @override
  void dispose() {
    _emailController.dispose();
    _phoneController.dispose();
    _locationController.dispose();
    _quickLinkImageController.dispose();
    _quickLinkUrlController.dispose();
    _quickLinkLabelController.dispose();
    _emailImageController.dispose();
    _emailLinkController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final emailAsync = ref.watch(contactEmailProvider);
    final phoneAsync = ref.watch(contactPhoneProvider);
    final locationAsync = ref.watch(contactLocationProvider);
    final quickLinkImageAsync = ref.watch(contactQuickLinkImageProvider);
    final quickLinkUrlAsync = ref.watch(contactQuickLinkUrlProvider);
    final quickLinkLabelAsync = ref.watch(contactQuickLinkLabelProvider);
    final emailImageAsync = ref.watch(contactEmailImageProvider);
    final emailLinkAsync = ref.watch(contactEmailLinkProvider);
    final controller = ref.read(adminControllerProvider);

    if (!_contactInitialized &&
        emailAsync.hasValue &&
        phoneAsync.hasValue &&
        locationAsync.hasValue) {
      _emailController.text = emailAsync.value ?? 'contact@kaaduk.org';
      _phoneController.text = phoneAsync.value ?? '+221 77 123 45 67';
      _locationController.text = locationAsync.value ?? 'Dakar, Sénégal';
      _contactInitialized = true;
    }

    if (!_quickLinkInitialized &&
        quickLinkImageAsync.hasValue &&
        quickLinkUrlAsync.hasValue &&
        quickLinkLabelAsync.hasValue) {
      _quickLinkImageController.text = quickLinkImageAsync.value ?? '';
      _quickLinkUrlController.text = quickLinkUrlAsync.value ?? '';
      _quickLinkLabelController.text = quickLinkLabelAsync.value ?? '';
      _quickLinkInitialized = true;
    }

    if (!_emailLinkInitialized &&
        emailImageAsync.hasValue &&
        emailLinkAsync.hasValue) {
      _emailImageController.text = emailImageAsync.value ?? '';
      _emailLinkController.text = emailLinkAsync.value ?? '';
      _emailLinkInitialized = true;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Contact')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Coordonnées', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _emailController,
            decoration: const InputDecoration(
                labelText: 'Email', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneController,
            decoration: const InputDecoration(
                labelText: 'Téléphone', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _locationController,
            decoration: const InputDecoration(
                labelText: 'Localisation', border: OutlineInputBorder()),
          ),
          const Divider(height: 40),
          Text('Email — personnalisation',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Optionnel. Remplace l\'icône par défaut et/ou le lien "mailto:" '
            '(par ex. pour ouvrir Gmail directement).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _emailImageController,
            decoration: const InputDecoration(
              labelText: 'Image (URL, optionnel)',
              hintText: 'https://...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _emailLinkController,
            decoration: InputDecoration(
              labelText: 'Lien personnalisé (URL, optionnel)',
              hintText: 'https://mail.google.com/mail/?view=cm&fs=1&to=...',
              border: const OutlineInputBorder(),
              errorText: _emailLinkError,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Laisser vide pour garder le comportement par défaut (ouvre l\'application email avec l\'adresse ci-dessus).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Divider(height: 40),
          Text('Lien rapide (WhatsApp, etc.)',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Optionnel. Une fois le lien renseigné, un bloc image + texte '
            'cliquable apparaît sur "Nous contacter" et ouvre ce lien.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _quickLinkImageController,
            decoration: const InputDecoration(
              labelText: 'Image (URL, optionnel)',
              hintText: 'https://...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _quickLinkLabelController,
            decoration: const InputDecoration(
              labelText: 'Texte affiché',
              hintText: 'Discutez avec nous sur WhatsApp',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _quickLinkUrlController,
            decoration: InputDecoration(
              labelText: 'Lien (URL)',
              hintText: 'https://wa.me/221771234567',
              border: const OutlineInputBorder(),
              errorText: _quickLinkUrlError,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () async {
              final quickLinkUrl = _quickLinkUrlController.text.trim();
              final quickLinkError =
                  quickLinkUrl.isEmpty ? null : validateMediaUrl(quickLinkUrl);
              final emailLink = _emailLinkController.text.trim();
              final emailLinkErr =
                  emailLink.isEmpty ? null : validateMediaUrl(emailLink);
              setState(() {
                _quickLinkUrlError = quickLinkError;
                _emailLinkError = emailLinkErr;
              });
              if (quickLinkError != null || emailLinkErr != null) return;
              await saveSetting(
                context,
                () async {
                  await controller.updateContactInfo(
                    email: _emailController.text.trim(),
                    phone: _phoneController.text.trim(),
                    location: _locationController.text.trim(),
                  );
                  await controller.updateContactEmailLink(
                    imageUrl: _emailImageController.text.trim(),
                    linkUrl: emailLink,
                  );
                  await controller.updateContactQuickLink(
                    imageUrl: _quickLinkImageController.text.trim(),
                    linkUrl: quickLinkUrl,
                    label: _quickLinkLabelController.text.trim(),
                  );
                },
                success: 'Contact enregistré.',
              );
            },
            child: const Text('Tout enregistrer'),
          ),
        ],
      ),
    );
  }
}
