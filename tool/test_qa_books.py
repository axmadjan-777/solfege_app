"""Offline tests for the two-account progress probe."""

import unittest
from copy import deepcopy

from qa_books import verify


class Account:
    def __init__(self, uid):
        self.uid = uid
        book = dict(user_id=uid, competencies={}, returns=[],
                    attempts=[dict(session_id=f"original-{uid}")])
        self.row = dict(book=book, revision=3, last_write_id=None)
        self.writes = []
        self.after_commit = None

    def read(self, uid):
        return deepcopy(self.row) if uid == self.uid else None

    def attempts(self, uid, session_id):
        row = self.read(uid)
        if not row:
            return []
        return [a["session_id"] for a in row["book"]["attempts"]
                if a["session_id"] == session_id]

    def save(self, book, revision, write_id):
        if book["user_id"] != self.uid:
            raise PermissionError()
        if write_id == self.row["last_write_id"]:
            if self.row["book"] != book:
                raise ValueError("Reused write id")
            return self.row["revision"]
        if revision != self.row["revision"]:
            raise ValueError("Revision conflict")
        self.row = dict(book=deepcopy(book), revision=revision + 1,
                        last_write_id=write_id)
        self.writes.append(deepcopy(book))
        if self.after_commit:
            callback, self.after_commit = self.after_commit, None
            callback()
        return revision + 1


class RestoreTest(unittest.TestCase):
    def setUp(self):
        self.a, self.b = self.accounts = [Account("A"), Account("B")]
        self.originals = [deepcopy(a.row["book"]) for a in self.accounts]

    def books(self):
        return [a.row["book"] for a in self.accounts]

    def test_both_books_restored(self):
        verify(self.accounts)
        self.assertEqual(self.books(), self.originals)
        for account in self.accounts:
            self.assertEqual(len(account.writes), 2)
            self.assertEqual(len(account.writes[0]["attempts"]), 2)

    def test_commit_followed_by_lost_ack(self):
        def lose_ack():
            raise TimeoutError("Lost acknowledgement")

        self.b.after_commit = lose_ack
        try:
            verify(self.accounts)
        except TimeoutError:
            pass
        self.assertIsNone(self.b.after_commit)
        self.assertEqual(self.books(), self.originals)
        self.assertEqual(len(self.b.writes), 2)

    def test_concurrent_edit_is_never_overwritten(self):
        other = deepcopy(self.originals[1])
        other["attempts"].append(dict(session_id="other-device"))

        def edit():
            self.b.save(other, self.b.row["revision"], "other-write")

        self.b.after_commit = edit
        with self.assertRaises(Exception):
            verify(self.accounts)
        self.assertEqual(self.books(), [self.originals[0], other])
        self.assertEqual(self.b.row["last_write_id"], "other-write")

    def test_missing_book_aborts_before_first_write(self):
        self.b.row = None
        with self.assertRaises(Exception):
            verify(self.accounts)
        self.assertEqual(self.a.writes + self.b.writes, [])
