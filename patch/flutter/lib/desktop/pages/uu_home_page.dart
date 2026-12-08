// CrossDesk-inspired home layout for the desktop main window.
//
// Keeps the `UuHomeView` entry point and constructor signature used by
// `desktop_home_page.dart`, while presenting a clean CrossDesk-style UI:
// - Soft ice-blue light theme / slate dark theme with tech-blue accent
// - Two-column "Local Desktop + Remote Connect" workspace on the home view
// - "DeskHub" (桌面墙) multi-device grid with online badges & one-click actions
// - Compact sidebar for quick navigation (Remote / DeskHub / Favorites / LAN / All)

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/formatter/id_formatter.dart';
import 'package:flutter_hbb/common/widgets/connection_page_title.dart';
import 'package:flutter_hbb/common/widgets/dialog.dart';
import 'package:flutter_hbb/common/widgets/peers_view.dart';
import 'package:flutter_hbb/consts.dart';
import 'package:flutter_hbb/desktop/pages/connection_page.dart';
import 'package:flutter_hbb/desktop/pages/desktop_tab_page.dart';
import 'package:flutter_hbb/models/peer_model.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';

enum _HomeSection { remote, deskhub, device, favorites, lan, all }

class UuHomeView extends StatefulWidget {
  final Widget assistHeader;
  final Widget idBoard;
  final Widget passwordBoard;
  final Widget helpCards;
  final Widget? sidebarFooter;

  const UuHomeView({
    Key? key,
    required this.assistHeader,
    required this.idBoard,
    required this.passwordBoard,
    required this.helpCards,
    this.sidebarFooter,
  }) : super(key: key);

  @override
  State<UuHomeView> createState() => _UuHomeViewState();
}

class _UuHomeViewState extends State<UuHomeView> {
  _HomeSection _section = _HomeSection.remote;
  String? _selectedPeerId;
  bool _recentExpanded = true;

  final IDTextEditingController _idController = IDTextEditingController();

  void _recentListener() => _onPeersChanged(gFFI.recentPeersModel);
  void _favListener() => _onPeersChanged(gFFI.favoritePeersModel);
  void _lanListener() => _onPeersChanged(gFFI.lanPeersModel);

  @override
  void initState() {
    super.initState();
    gFFI.recentPeersModel.addListener(_recentListener);
    gFFI.favoritePeersModel.addListener(_favListener);
    gFFI.lanPeersModel.addListener(_lanListener);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      bind.mainLoadRecentPeers();
      bind.mainLoadFavPeers();
      bind.mainLoadLanPeers();
      if (_idController.text.isEmpty) {
        bind.mainGetLastRemoteId().then((lastRemoteId) {
          if (mounted && _idController.text.isEmpty && lastRemoteId.isNotEmpty) {
            _idController.id = lastRemoteId;
          }
        });
      }
    });
  }

  @override
  void dispose() {
    gFFI.recentPeersModel.removeListener(_recentListener);
    gFFI.favoritePeersModel.removeListener(_favListener);
    gFFI.lanPeersModel.removeListener(_lanListener);
    _idController.dispose();
    super.dispose();
  }

  /// Favorites first, then recent sessions that are not already favorites.
  List<Peer> get _devices {
    final favs = gFFI.favoritePeersModel.peers;
    final favIds = favs.map((p) => p.id).toSet();
    return [
      ...favs,
      ...gFFI.recentPeersModel.peers.where((p) => !favIds.contains(p.id)),
    ];
  }

  Peer? get _selectedPeer {
    for (final peer in _devices) {
      if (peer.id == _selectedPeerId) return peer;
    }
    return null;
  }

  void _onPeersChanged(Peers model) {
    if (!mounted) return;
    if (model.event == UpdateEvent.load) {
      final devices = _devices;
      if (devices.isNotEmpty) {
        bind.queryOnlines(ids: devices.map((p) => p.id).toList());
      }
      if (_selectedPeerId != null &&
          !devices.any((p) => p.id == _selectedPeerId)) {
        _selectedPeerId = devices.isEmpty ? null : devices.first.id;
      }
    }
    setState(() {});
  }

  String _peerName(Peer peer) {
    if (peer.alias.isNotEmpty) return peer.alias;
    if (peer.hostname.isNotEmpty) return peer.hostname;
    if (peer.username.isNotEmpty) return peer.username;
    return formatID(peer.id);
  }

  Color _surfaceBg(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF111827) : const Color(0xFFEDF4FC);
  }

  Color _sidebarBg(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF0F172A) : const Color(0xFFF6FAFF);
  }

  Color _cardBg(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF1E293B) : Colors.white;
  }

  Color _cardBorder(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF334155) : const Color(0xFFD8E4F2);
  }

  Color _mutedText(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSidebar(context),
        VerticalDivider(width: 1, color: _cardBorder(context)),
        Expanded(child: _buildMain(context)),
      ],
    );
  }

  // ---------------------------------------------------------------- sidebar

  Widget _buildSidebar(BuildContext context) {
    final devices = _devices;
    return Container(
      width: 224,
      color: _sidebarBg(context),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF3B82F6), Color(0xFF1D4ED8)],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.desktop_windows_rounded,
                      size: 17, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        translate('远程桌面'),
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'P2P Direct Ready',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: MyTheme.accent.withOpacity(0.85),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: _cardBorder(context).withOpacity(0.7)),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _navRow(
                    context,
                    icon: Icons.bolt_rounded,
                    title: translate('远程控制'),
                    selected: _section == _HomeSection.remote,
                    onTap: () =>
                        setState(() => _section = _HomeSection.remote),
                  ),
                  _navRow(
                    context,
                    icon: Icons.grid_view_rounded,
                    title: translate('桌面墙'),
                    trailingCount: devices.length,
                    selected: _section == _HomeSection.deskhub,
                    onTap: () =>
                        setState(() => _section = _HomeSection.deskhub),
                  ),
                  _navRow(
                    context,
                    icon: Icons.star_outline_rounded,
                    title: translate('收藏设备'),
                    selected: _section == _HomeSection.favorites,
                    onTap: () =>
                        setState(() => _section = _HomeSection.favorites),
                  ),
                  _navRow(
                    context,
                    icon: Icons.radar_rounded,
                    title: translate('局域网发现'),
                    selected: _section == _HomeSection.lan,
                    onTap: () => setState(() => _section = _HomeSection.lan),
                  ),
                  _navRow(
                    context,
                    icon: Icons.storage_rounded,
                    title: translate('全部设备'),
                    selected: _section == _HomeSection.all,
                    onTap: () => setState(() => _section = _HomeSection.all),
                  ),
                  if (devices.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _groupHeader(
                      context,
                      title: translate('快捷设备'),
                      expanded: _recentExpanded,
                      onTap: () =>
                          setState(() => _recentExpanded = !_recentExpanded),
                    ),
                    if (_recentExpanded)
                      ...devices.take(12).map((peer) => _deviceRow(context, peer)),
                  ],
                ],
              ),
            ),
          ),
          if (widget.sidebarFooter != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: widget.sidebarFooter!,
            ),
          Divider(height: 1, color: _cardBorder(context).withOpacity(0.7)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: _navRow(
              context,
              icon: Icons.settings_outlined,
              title: translate('Settings'),
              selected: false,
              onTap: DesktopTabPage.onAddSetting,
            ),
          ),
        ],
      ),
    );
  }

  Widget _groupHeader(
    BuildContext context, {
    required String title,
    required bool expanded,
    required VoidCallback onTap,
  }) {
    final muted = _mutedText(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: muted,
                  letterSpacing: 0.3,
                ),
              ),
            ),
            Icon(
              expanded ? Icons.expand_less : Icons.expand_more,
              size: 16,
              color: muted,
            ),
          ],
        ),
      ),
    );
  }

  Widget _deviceRow(BuildContext context, Peer peer) {
    final selected =
        _section == _HomeSection.device && peer.id == _selectedPeerId;
    return _sidebarRowShell(
      context,
      selected: selected,
      onTap: () => setState(() {
        _selectedPeerId = peer.id;
        _section = _HomeSection.device;
      }),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: peer.online
                  ? const Color(0xFF22C55E)
                  : const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(width: 8),
          getPlatformImage(peer.platform, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _peerName(peer),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                color: selected ? MyTheme.accent : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _navRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required bool selected,
    required VoidCallback onTap,
    int? trailingCount,
  }) {
    final textColor = Theme.of(context).textTheme.titleLarge?.color;
    return _sidebarRowShell(
      context,
      selected: selected,
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: selected ? MyTheme.accent : _mutedText(context),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? MyTheme.accent : textColor,
              ),
            ),
          ),
          if (trailingCount != null && trailingCount > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? MyTheme.accent.withOpacity(0.15)
                    : _cardBorder(context).withOpacity(0.5),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$trailingCount',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: selected ? MyTheme.accent : _mutedText(context),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sidebarRowShell(
    BuildContext context, {
    required bool selected,
    required VoidCallback onTap,
    required Widget child,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? (isDark
                    ? MyTheme.accent.withOpacity(0.18)
                    : const Color(0xFFE0ECFF))
                : null,
            borderRadius: BorderRadius.circular(10),
          ),
          child: child,
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- main

  Widget _buildMain(BuildContext context) {
    final Widget page;
    switch (_section) {
      case _HomeSection.remote:
        page = _buildRemoteWorkspace(context);
        break;
      case _HomeSection.deskhub:
        page = _buildDeskHubPage(context);
        break;
      case _HomeSection.device:
        final peer = _selectedPeer;
        page = peer == null
            ? _buildRemoteWorkspace(context)
            : _buildDeviceDetail(context, peer);
        break;
      case _HomeSection.favorites:
        page = _buildPeersPage(
          context,
          title: translate('收藏设备'),
          child: FavoritePeersView(),
        );
        break;
      case _HomeSection.lan:
        page = _buildPeersPage(
          context,
          title: translate('局域网发现'),
          child: DiscoveredPeersView(),
        );
        break;
      case _HomeSection.all:
        return Container(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: const ConnectionPage(),
        );
    }
    return Container(
      color: _surfaceBg(context),
      child: Column(
        children: [
          Expanded(child: page),
          Divider(height: 1, color: _cardBorder(context)),
          Container(
            color: _cardBg(context),
            child: OnlineStatusWidget(),
          ),
        ],
      ),
    );
  }

  Widget _buildPeersPage(BuildContext context,
      {required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
          child: Text(title,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        ),
        Expanded(child: child),
      ],
    );
  }

  // ------------------------------------------------ CrossDesk Remote Workspace

  Widget _buildRemoteWorkspace(BuildContext context) {
    final devices = _devices;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          widget.assistHeader,
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCol = constraints.maxWidth >= 700;
              final localCard = _buildLocalDesktopCard(context);
              final remoteCard = _buildConnectCard(context);
              if (twoCol) {
                return IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: localCard),
                      const SizedBox(width: 16),
                      Expanded(child: remoteCard),
                    ],
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  localCard,
                  const SizedBox(height: 14),
                  remoteCard,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          widget.helpCards,
          if (devices.isNotEmpty) ...[
            const SizedBox(height: 22),
            Row(
              children: [
                Text(
                  translate('最近连接'),
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () =>
                      setState(() => _section = _HomeSection.deskhub),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        translate('进入桌面墙'),
                        style: TextStyle(
                            fontSize: 13,
                            color: MyTheme.accent,
                            fontWeight: FontWeight.w600),
                      ),
                      Icon(Icons.chevron_right_rounded,
                          size: 18, color: MyTheme.accent),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _buildDeskHubGrid(context, devices.take(6).toList()),
          ],
        ],
      ),
    );
  }

  Widget _buildLocalDesktopCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: _cardBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: MyTheme.accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.computer_rounded,
                    size: 18, color: MyTheme.accent),
              ),
              const SizedBox(width: 10),
              Text(
                translate('本机桌面'),
                style:
                    const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 10),
          widget.idBoard,
          widget.passwordBoard,
        ],
      ),
    );
  }

  Widget _buildConnectCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 20),
      decoration: BoxDecoration(
        color: _cardBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.cast_connected_rounded,
                        size: 18, color: Color(0xFF10B981)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: getConnectionPageTitle(context, false)),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _idController,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.visiblePassword,
                style: const TextStyle(
                    fontFamily: 'WorkSans',
                    fontSize: 21,
                    fontWeight: FontWeight.w600,
                    height: 1.4),
                maxLines: 1,
                cursorColor: MyTheme.accent,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: _surfaceBg(context).withOpacity(0.65),
                  counterText: '',
                  hintText: translate('Enter Remote ID'),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: _cardBorder(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: _cardBorder(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: MyTheme.accent, width: 1.5),
                  ),
                ),
                inputFormatters: [IDTextInputFormatter()],
                onSubmitted: (_) => _onConnect(),
              ).workaroundFreezeLinuxMint(),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: MyTheme.accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        textStyle: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600),
                      ),
                      onPressed: _onConnect,
                      icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                      label: Text(translate('Connect')),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(
                    color: _surfaceBg(context).withOpacity(0.7),
                    border: Border.all(color: _cardBorder(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: PopupMenuButton<String>(
                    tooltip: translate('More'),
                    icon: const Icon(Icons.more_horiz_rounded, size: 20),
                    onSelected: (value) {
                      switch (value) {
                        case 'file':
                          _onConnect(isFileTransfer: true);
                          break;
                        case 'camera':
                          _onConnect(isViewCamera: true);
                          break;
                        case 'terminal':
                          _onConnect(isTerminal: true);
                          break;
                        case 'tcp':
                          _onConnect(isTcpTunneling: true);
                          break;
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                          value: 'file',
                          child: Text(translate('Transfer file'))),
                      PopupMenuItem(
                          value: 'camera',
                          child: Text(translate('View camera'))),
                      PopupMenuItem(
                          value: 'terminal',
                          child: Text(translate('Terminal'))),
                      if (isDesktop)
                        PopupMenuItem(
                            value: 'tcp',
                            child: Text(translate('TCP tunneling'))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------ CrossDesk DeskHub (桌面墙)

  Widget _buildDeskHubPage(BuildContext context) {
    final devices = _devices;
    final onlineCount = devices.where((p) => p.online).length;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                translate('桌面墙'),
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(width: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: MyTheme.accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$onlineCount / ${devices.length} ${translate('在线')}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: MyTheme.accent,
                  ),
                ),
              ),
              const Spacer(),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  bind.mainLoadRecentPeers();
                  bind.mainLoadFavPeers();
                  if (devices.isNotEmpty) {
                    bind.queryOnlines(ids: devices.map((p) => p.id).toList());
                  }
                },
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: Text(translate('刷新')),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (devices.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 64),
              decoration: BoxDecoration(
                color: _cardBg(context),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _cardBorder(context)),
              ),
              child: Column(
                children: [
                  Icon(Icons.desktop_access_disabled_rounded,
                      size: 44, color: _mutedText(context)),
                  const SizedBox(height: 12),
                  Text(
                    translate('暂无设备，点击「远程控制」发起首次连接'),
                    style: TextStyle(fontSize: 14, color: _mutedText(context)),
                  ),
                ],
              ),
            )
          else
            _buildDeskHubGrid(context, devices),
        ],
      ),
    );
  }

  Widget _buildDeskHubGrid(BuildContext context, List<Peer> devices) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final cols = width >= 960
            ? 3
            : width >= 580
                ? 2
                : 1;
        const spacing = 14.0;
        final itemWidth = (width - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: devices
              .map((peer) => SizedBox(
                    width: itemWidth,
                    child: _buildDeskHubCard(context, peer),
                  ))
              .toList(),
        );
      },
    );
  }

  Widget _buildDeskHubCard(BuildContext context, Peer peer) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: _cardBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            onTap: () => connect(context, peer.id),
            child: Container(
              height: 92,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(13)),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: peer.online
                      ? (isDark
                          ? [const Color(0xFF1E3A8A), const Color(0xFF1E293B)]
                          : [const Color(0xFFDBEAFE), const Color(0xFFEFF6FF)])
                      : (isDark
                          ? [const Color(0xFF1F2937), const Color(0xFF111827)]
                          : [const Color(0xFFF1F5F9), const Color(0xFFF8FAFC)]),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      getPlatformImage(peer.platform, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _peerName(peer),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                      _onlineBadge(peer.online),
                    ],
                  ),
                  Row(
                    children: [
                      Text(
                        formatID(peer.id),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontFamily: 'WorkSans',
                          color: _mutedText(context),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: peer.online ? MyTheme.accent : _mutedText(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Divider(height: 1, color: _cardBorder(context)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 32),
                  ),
                  onPressed: () => connect(context, peer.id),
                  icon: Icon(Icons.play_arrow_rounded,
                      size: 16, color: MyTheme.accent),
                  label: Text(
                    translate('连接'),
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: MyTheme.accent),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: translate('文件传输'),
                  iconSize: 17,
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      connect(context, peer.id, isFileTransfer: true),
                  icon: const Icon(Icons.folder_outlined),
                ),
                IconButton(
                  tooltip: translate('终端'),
                  iconSize: 17,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => connect(context, peer.id, isTerminal: true),
                  icon: const Icon(Icons.terminal_rounded),
                ),
                PopupMenuButton<String>(
                  tooltip: translate('More'),
                  icon: const Icon(Icons.more_horiz_rounded, size: 18),
                  padding: EdgeInsets.zero,
                  onSelected: (value) =>
                      _onPeerMenuSelected(context, peer, value),
                  itemBuilder: (context) => _peerMenuItems(context, peer),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------- device detail

  Widget _buildDeviceDetail(BuildContext context, Peer peer) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 20, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              getPlatformImage(peer.platform, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _peerName(peer),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700),
                ),
              ),
              _onlineBadge(peer.online),
              const SizedBox(width: 12),
              Text(
                formatID(peer.id),
                style: TextStyle(fontSize: 13, color: _mutedText(context)),
              ),
              IconButton(
                tooltip: translate('Settings'),
                icon: Icon(Icons.more_vert_outlined,
                    size: 20, color: _mutedText(context)),
                onPressed: DesktopTabPage.onAddSetting,
              ),
            ],
          ),
          const SizedBox(height: 18),
          _buildPreviewCard(context, peer),
        ],
      ),
    );
  }

  Widget _onlineBadge(bool online) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: online
            ? const Color(0xFF22C55E).withOpacity(0.14)
            : const Color(0xFF94A3B8).withOpacity(0.18),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: online
                  ? const Color(0xFF22C55E)
                  : const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            translate(online ? '在线' : '离线'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: online
                  ? const Color(0xFF16A34A)
                  : const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewCard(BuildContext context, Peer peer) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder(context)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          children: [
            InkWell(
              onTap: () => connect(context, peer.id),
              child: Container(
                height: 230,
                width: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF3B82F6),
                      Color(0xFF2563EB),
                      Color(0xFF1E40AF),
                    ],
                  ),
                ),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.16),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          translate('进入桌面'),
                          style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w600,
                              color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                        const Icon(Icons.arrow_forward_rounded,
                            color: Colors.white, size: 21),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Container(
              color: _cardBg(context),
              child: Row(
                children: _buildActionItems(context, peer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildActionItems(BuildContext context, Peer peer) {
    final actions = <(IconData, String, VoidCallback)>[
      (
        Icons.folder_outlined,
        translate('文件传输'),
        () => connect(context, peer.id, isFileTransfer: true),
      ),
      (
        Icons.play_circle_outlined,
        translate('观看模式'),
        () => _connectViewOnly(context, peer),
      ),
      (
        Icons.terminal_rounded,
        translate('终端'),
        () => connect(context, peer.id, isTerminal: true),
      ),
      if (peer.platform != kPeerPlatformAndroid)
        (
          Icons.settings_ethernet_outlined,
          translate('端口映射'),
          () => connect(context, peer.id, isTcpTunneling: true),
        ),
    ];
    final items = <Widget>[];
    for (var i = 0; i < actions.length; i++) {
      if (i > 0) {
        items.add(Container(
            width: 1, height: 24, color: _cardBorder(context)));
      }
      final action = actions[i];
      items.add(Expanded(
        child: InkWell(
          onTap: action.$3,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 15),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(action.$1, size: 19, color: MyTheme.accent),
                const SizedBox(width: 7),
                Text(action.$2, style: const TextStyle(fontSize: 13.5)),
              ],
            ),
          ),
        ),
      ));
    }
    items.add(Container(width: 1, height: 24, color: _cardBorder(context)));
    items.add(
      SizedBox(
        width: 60,
        child: PopupMenuButton<String>(
          tooltip: translate('More'),
          icon: const Icon(Icons.more_horiz_rounded, size: 20),
          onSelected: (value) => _onPeerMenuSelected(context, peer, value),
          itemBuilder: (context) => _peerMenuItems(context, peer),
        ),
      ),
    );
    return items;
  }

  List<PopupMenuEntry<String>> _peerMenuItems(
      BuildContext context, Peer peer) {
    final isFav =
        gFFI.favoritePeersModel.peers.any((p) => p.id == peer.id);
    return [
      PopupMenuItem(
        value: 'view_camera',
        child: Text(translate('View camera')),
      ),
      if (isWindows && peer.platform == kPeerPlatformWindows)
        PopupMenuItem(
          value: 'rdp',
          child: Text(translate('RDP')),
        ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'rename',
        child: Text(translate('Rename')),
      ),
      PopupMenuItem(
        value: 'fav',
        child: Text(
            translate(isFav ? 'Remove from Favorites' : 'Add to Favorites')),
      ),
      PopupMenuItem(
        value: 'copy_id',
        child: Text(translate('Copy ID')),
      ),
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'delete',
        child: Text(translate('Delete'),
            style: const TextStyle(color: Colors.red)),
      ),
    ];
  }

  Future<void> _onPeerMenuSelected(
      BuildContext context, Peer peer, String value) async {
    switch (value) {
      case 'view_camera':
        connect(context, peer.id, isViewCamera: true);
        break;
      case 'rdp':
        connect(context, peer.id, isRDP: true);
        break;
      case 'rename':
        final oldName =
            await bind.mainGetPeerOption(id: peer.id, key: 'alias');
        renameDialog(
          oldName: oldName,
          onSubmit: (String newName) async {
            if (newName != oldName) {
              await bind.mainSetPeerAlias(id: peer.id, alias: newName);
              showToast(translate('Successful'));
              bind.mainLoadRecentPeers();
              bind.mainLoadFavPeers();
            }
          },
        );
        break;
      case 'fav':
        final favs = (await bind.mainGetFav()).toList();
        if (favs.contains(peer.id)) {
          favs.remove(peer.id);
        } else {
          favs.add(peer.id);
        }
        await bind.mainStoreFav(favs: favs);
        bind.mainLoadFavPeers();
        showToast(translate('Successful'));
        break;
      case 'copy_id':
        Clipboard.setData(ClipboardData(text: peer.id));
        showToast(translate('Copied'));
        break;
      case 'delete':
        deleteConfirmDialog(() async {
          final favs = (await bind.mainGetFav()).toList();
          if (favs.remove(peer.id)) {
            await bind.mainStoreFav(favs: favs);
            bind.mainLoadFavPeers();
          }
          await bind.mainRemovePeer(id: peer.id);
          bind.mainLoadRecentPeers();
          showToast(translate('Successful'));
        },
            '${translate('Delete')} "${_peerName(peer)}"?');
        break;
    }
  }

  Future<void> _connectViewOnly(BuildContext context, Peer peer) async {
    final oldValue =
        await bind.mainGetPeerOption(id: peer.id, key: kOptionViewOnly);
    await bind.mainSetPeerOption(
        id: peer.id,
        key: kOptionViewOnly,
        value: bool2option(kOptionViewOnly, true));
    await connect(context, peer.id);
    Future.delayed(const Duration(seconds: 5), () async {
      await bind.mainSetPeerOption(
          id: peer.id, key: kOptionViewOnly, value: oldValue);
    });
  }

  void _onConnect({
    bool isFileTransfer = false,
    bool isViewCamera = false,
    bool isTerminal = false,
    bool isTcpTunneling = false,
  }) {
    connect(
      context,
      _idController.id,
      isFileTransfer: isFileTransfer,
      isViewCamera: isViewCamera,
      isTerminal: isTerminal,
      isTcpTunneling: isTcpTunneling,
    );
  }
}
