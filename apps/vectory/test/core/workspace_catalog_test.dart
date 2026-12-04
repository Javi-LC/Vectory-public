import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:vectory/src/core/workspace/workspace_catalog.dart';

void main() {
  test(
    'catalog v1 round-trips independent names, folders, dates and trash',
    () {
      final time = DateTime.utc(2026, 10, 2, 10);
      final catalog = WorkspaceCatalog(
        revision: 7,
        folders: [
          WorkspaceFolder(id: 'root', name: 'Marca', createdAt: time),
          const WorkspaceFolder(
            id: 'child',
            name: 'Recursos',
            parentId: 'root',
            trashed: true,
          ),
        ],
        projects: [
          WorkspaceProject(
            id: 'project-1',
            name: 'Cartel',
            folderId: 'child',
            createdAt: time,
            modifiedAt: time,
            trashed: false,
          ),
        ],
      );
      final decoded = WorkspaceCatalog.decode(catalog.encode());
      expect(decoded.encode(), catalog.encode());
      expect(() => decoded.folders.clear(), throwsUnsupportedError);
      expect(decoded.projects.single.createdAt, time);
    },
  );
  test(
    'catalog rejects cycles, unknown parents, duplicate IDs and path-like IDs',
    () {
      expect(
        () => WorkspaceCatalog(
          folders: [
            const WorkspaceFolder(id: 'a', name: 'A', parentId: 'b'),
            const WorkspaceFolder(id: 'b', name: 'B', parentId: 'a'),
          ],
        ),
        throwsFormatException,
      );
      expect(
        () => WorkspaceCatalog(
          folders: [
            const WorkspaceFolder(id: 'a', name: 'A', parentId: 'missing'),
          ],
        ),
        throwsFormatException,
      );
      expect(
        () => WorkspaceCatalog(
          projects: [
            const WorkspaceProject(id: 'a'),
            const WorkspaceProject(id: 'a'),
          ],
        ),
        throwsFormatException,
      );
      expect(
        () => WorkspaceCatalog(
          projects: [const WorkspaceProject(id: '../escape')],
        ),
        throwsFormatException,
      );
      expect(
        () => WorkspaceCatalog(
          folders: [const WorkspaceFolder(id: 'a', name: '')],
        ),
        throwsFormatException,
      );
    },
  );
  test('decode rejects unknown versions, invalid dates and non-boolean trash flags', () {
    final map = jsonDecode(
      WorkspaceCatalog(projects: [const WorkspaceProject(id: 'a')]).encode(),
    ) as Map<String, dynamic>;
    map['workspaceVersion'] = 2;
    expect(
      () => WorkspaceCatalog.decode(jsonEncode(map)),
      throwsFormatException,
    );
    map['workspaceVersion'] = 1;
    (map['projects'] as List).first['trashed'] = 'true';
    expect(
      () => WorkspaceCatalog.decode(jsonEncode(map)),
      throwsFormatException,
    );
    (map['projects'] as List).first['trashed'] = false;
    (map['projects'] as List).first['createdAt'] = 'yesterday';
    expect(
      () => WorkspaceCatalog.decode(jsonEncode(map)),
      throwsFormatException,
    );
  });
}
