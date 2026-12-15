# App Store metadata (T10.12)

Source of the texts typed into App Store Connect › Do It Remotely › page produit (iOS and macOS).
Primary language: French; English (U.S.) is the second localization.
App name: "Do It Remotely" in both languages ("Do It Remotely" is taken in English (U.S.)); the bundle id and SKU keep remotedeck.
The macOS description swaps the "iPhone and iPad" section for an "On the Mac" one (tabs, status dots, history).

Support URL: https://vincentlauriat.github.io/DoItRemotely/
Marketing URL: https://vincentlauriat.github.io/DoItRemotely/
Privacy policy URL: https://vincentlauriat.github.io/DoItRemotely/privacy.html

## Français

**Sous-titre** (30 max): Bureaux distants, VNC et SSH

**Texte promotionnel** (170 max):
Vos Mac distants, vos PC VNC, vos Raspberry Pi et vos serveurs SSH dans une seule app native, avec synchronisation iCloud et un assistant Claude qui demande avant d'agir.

**Mots-clés** (100 max):
vnc,ssh,bureau distant,terminal,raspberry,sftp,ard,partage écran,serveur,mac,linux,claude

**Description**:
Do It Remotely ouvre vos écrans distants et vos terminaux dans une seule app native.

ÉCRANS DISTANTS
• Mac avec le Partage d'écran ou Apple Remote Desktop, y compris l'authentification Apple
• PC et serveurs VNC, environnements Claude computer use
• Bibliothèque de machines, groupes, recherche, découverte automatique sur le réseau local
• Clavier et souris complets, raccourcis système, presse-papiers partagé à la demande
• Reconnexion automatique après une coupure réseau ou une mise en veille

TERMINAL SSH
• Serveurs Linux, Raspberry Pi, machines virtuelles dans le cloud
• Clés ed25519, ECDSA et RSA, vérification des clés d'hôte
• Redirections de ports enregistrées par machine
• Envoi et téléchargement de fichiers par SFTP

SUR IPHONE ET IPAD
• Pavé tactile ou toucher direct, zoom au pincement, barre de touches
• Clavier, souris et pavé tactile matériels sur iPad, une fenêtre par session
• Postures du Duo : à moitié plié, l'écran au-dessus et le clavier en dessous

ASSISTANT CLAUDE (FACULTATIF)
Avec votre propre clé API Anthropic, Claude peut voir l'écran ou le terminal et proposer des actions. Chaque clic, frappe ou commande attend votre confirmation.

CONFIDENTIALITÉ
Pas de compte, pas de mesure d'audience, aucun traceur. Vos machines se synchronisent dans votre iCloud privé, vos mots de passe et vos clés restent dans le Trousseau.

Les connexions VNC ne sont pas chiffrées : sur Internet, préférez un VPN ou SSH. Do It Remotely vous prévient avant toute connexion non chiffrée vers une adresse publique.

## English (U.S.)

**Name**: Do It Remotely

**Subtitle**: Remote desktops, VNC and SSH

**Promotional text**:
Your remote Macs, VNC PCs, Raspberry Pis and SSH servers in one native app, with iCloud sync and a Claude assistant that asks before it acts.

**Keywords**:
vnc,ssh,remote desktop,terminal,raspberry pi,sftp,ard,screen sharing,server,mac,linux,claude

**Description**:
Do It Remotely opens your remote screens and terminals in one native app.

REMOTE SCREENS
• Macs with Screen Sharing or Apple Remote Desktop, including Apple authentication
• VNC PCs and servers, Claude computer use environments
• Machine library, groups, search, automatic discovery on the local network
• Full keyboard and mouse, system shortcuts, clipboard shared on demand
• Automatic reconnection after a network drop or sleep

SSH TERMINAL
• Linux servers, Raspberry Pi, cloud virtual machines
• ed25519, ECDSA and RSA keys, host key verification
• Port forwards saved per machine
• File upload and download over SFTP

ON IPHONE AND IPAD
• Trackpad or direct touch, pinch to zoom, key row
• Hardware keyboard, mouse and trackpad on iPad, one window per session
• Duo postures: half folded, the screen above and the keyboard below

CLAUDE ASSISTANT (OPTIONAL)
With your own Anthropic API key, Claude can see the screen or the terminal and suggest actions. Every click, keystroke or command waits for your confirmation.

PRIVACY
No account, no analytics, no tracker. Your machines sync through your private iCloud, your passwords and keys stay in the Keychain.

VNC connections are not encrypted: over the Internet, use a VPN or SSH. Do It Remotely warns you before any unencrypted connection to a public address.

## App Review notes

No account or sign-in is needed. Every feature works on a machine you add yourself; to try one without a server, launch the app and use the Library (no network access happens until you connect).

- Remote screens use the RFB/VNC protocol to machines the user configures. Nothing connects at launch.
- macOS: system keyboard shortcuts (⌘Tab, ⌘Space) are forwarded to the remote machine only while a session window has keyboard capture and the user has granted Accessibility; ⌃⌥⌘R releases capture.
- macOS: the network.server entitlement is used only for SSH local port forwards, which listen on 127.0.0.1 / ::1.
- Local Network permission: used to reach machines on the user's network and to discover them with Bonjour.
- The optional Claude assistant calls api.anthropic.com with the user's own API key, only when the user asks; every action needs confirmation.
- Encryption: SSH (swift-nio-ssh, Citadel) and HTTPS only, for authentication and transport.

## Export compliance (2026-12-14)

Answer: **exempt** (`ITSAppUsesNonExemptEncryption = NO`, already in every build).

- Confidentiality of user data goes through Apple's own cryptography only: the SSH transport (swift-nio-ssh: AES-GCM, ECDH/Curve25519) uses swift-crypto's `Crypto`, which is CryptoKit on Apple platforms; HTTPS (Claude API, Help) uses URLSession.
- The third-party crypto code linked in (BoringSSL inside swift-crypto's `_CryptoExtras`, vendored Citadel) is used only for authentication: RSA signatures, decrypting the user's own OpenSSH key file (bcrypt + AES-CTR), and the Apple Remote Desktop Diffie-Hellman password exchange (CommonCrypto). EAR Cat. 5 Part 2, Note 3 / 5A002 Technical Note: authentication, including protection of keys and passwords, is not controlled.
- No proprietary or non-standard algorithm.
- Consequence: no ERN, no annual self-classification report, no French ANSSI declaration needed.
- Revisit if a build ever encrypts data with code outside the OS (for example Citadel's `aes128-ctr` transport, SFTP-level encryption, or a non-Apple TLS stack).

## Mac App Store review, 1.2.0 (7) (2026-12-15)

The first Mac submission was rejected by Apple's automated analysis on two points: guideline 2.1 (the `network.server` entitlement "without matching functionality") and guideline 2.4.5 (suspected "VPN functionality"). No code change was needed: the same build was resubmitted on 2026-12-15 after we replied in App Store Connect. The text below was added to the end of the Mac version's App Review notes; the reply in the review thread said the same thing in more detail. If the iOS build, which has the same entitlement and SSH forwards, ever gets the same questions, give the same answer.

> NETWORK SERVER ENTITLEMENT: SSH sessions support local port forwarding (like "ssh -L"). For each saved rule (e.g. local 8080 -> remote port 80) the app listens on the loopback interface only (127.0.0.1 and ::1, never external interfaces) and tunnels accepted connections through the user's SSH session to their own server, e.g. to open a router's web UI at http://localhost:8080. This needs com.apple.security.network.server. To test: add a forward in an SSH machine's editor, connect, then "Open in Browser" in the session toolbar's network menu.
>
> NO VPN: The app has no VPN functionality. It uses no NetworkExtension or VPN/packet-tunnel API and does not route or inspect device traffic; the only tunnelling is per-port SSH forwarding started by the user. The app collects no user information; nothing is sent to us or any third party. Connections go directly to machines the user configures; saved machines sync only through the user's private iCloud database.

Keep `network.server`: removing it breaks the port forwards. Any future use of NetworkExtension would make the VPN answer above false.
