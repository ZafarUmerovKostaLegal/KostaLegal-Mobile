import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/contacts_models.dart';

abstract class ContactActions {
  const ContactActions();

  Future<bool> open(Uri uri);
  Future<void> saveToPhone(ContactCard card);
}

class DeviceContactActions extends ContactActions {
  const DeviceContactActions();

  @override
  Future<bool> open(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> saveToPhone(ContactCard card) async {
    final company = card.isClient ? card.subtitle : 'Kosta Legal';
    await FlutterContacts.native.showCreator(
      contact: Contact(
        name: Name(first: card.name),
        phones: [if (card.phone.isNotEmpty) Phone(number: card.phone)],
        emails: [
          if (card.email.isNotEmpty)
            Email(address: card.email, label: const Label(EmailLabel.work)),
        ],
        organizations: [
          Organization(
            name: company,
            jobTitle: card.isClient || card.subtitle.isEmpty
                ? null
                : card.subtitle,
          ),
        ],
      ),
    );
  }
}
