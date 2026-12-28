"""Opt-in QA only. Restore book JSON, retaining revision history."""
from base64 import urlsafe_b64decode
from datetime import datetime, timezone
from http.client import HTTPSConnection
import json
import os
import re
import sys
import time
from uuid import UUID, uuid4


class Failure(Exception):
    """Only fixed diagnostic strings may reach the Actions log."""


class ConcurrentEdit(Failure):
    pass


def require(condition, message):
    if not condition:
        raise Failure(message)


def client_config(env):
    require(env.get('QA_LIVE') == '1', 'Live QA is disabled')
    ref = env['QA_PROJECT_REF']
    host = f'{ref}.supabase.co'
    require(re.fullmatch(r'[a-z0-9]{20}', ref)
            and env['QA_SUPABASE_URL'].rstrip('/') == f'https://{host}',
            'Unexpected QA host')
    key = env['QA_SUPABASE_PUBLISHABLE_KEY']
    if not re.fullmatch(r'sb_publishable_[A-Za-z0-9_-]{16,}', key):
        header, payload, _ = key.split('.')
        claims = json.loads(urlsafe_b64decode(payload + '==='))
        require(json.loads(urlsafe_b64decode(header + '==='))['alg'] == 'HS256'
                and claims['role'] == 'anon' and claims['ref'] == ref
                and claims['iss'] == 'supabase' and claims['exp'] > time.time(),
                'Expected a public client key for QA')
    users = [tuple(env[f'QA_USER_{label}_{field}']
                   for field in ('ID', 'EMAIL', 'PASSWORD')) for label in 'AB']
    require(all(all(user) and str(UUID(user[0])) == user[0] for user in users)
            and users[0][0] != users[1][0]
            and users[0][1].casefold() != users[1][1].casefold(),
            'Two distinct QA accounts required')
    return host, key, users


class Account:
    def __init__(self, host, key, uid, email, password):
        self.uid = uid
        self.host = host
        self.headers = {'apikey': key, 'Content-Type': 'application/json'}
        result = self.request('/auth/v1/token?grant_type=password',
                              dict(email=email, password=password))
        require(result['user']['id'] == uid, 'Unexpected QA identity')
        self.headers['Authorization'] = 'Bearer ' + result['access_token']

    def request(self, path, data=None):
        conn = HTTPSConnection(self.host, timeout=15)
        try:
            body = json.dumps(data).encode() if data is not None else None
            conn.request('POST' if body else 'GET', path, body, self.headers)
            response = conn.getresponse()
            require(response.status == 200,
                    f'QA {path.split("?")[0]} returned HTTP {response.status}')
            return json.loads(response.read())
        finally:
            conn.close()

    def read(self, uid):
        rows = self.request('/rest/v1/practice_books?select=book,revision,'
                            f'last_write_id&user_id=eq.{uid}')
        return rows[0] if rows else None

    def attempts(self, uid, session_id):
        rows = self.request('/rest/v1/practice_attempts?select=session_id'
                            f'&user_id=eq.{uid}&session_id=eq.{session_id}')
        return [r['session_id'] for r in rows]

    def save(self, book, revision, write_id):
        return self.request('/rest/v1/rpc/save_practice_book',
                            dict(p_user_id=self.uid, p_book=book,
                                 p_expected_revision=revision, p_write_id=write_id))


def restore(owner, before, temporary, marker, session):
    restore_id = str(uuid4())
    for attempt in range(3):
        try:
            row = owner.read(owner.uid)
            if row and row['book'] == before['book']:
                require(not owner.attempts(owner.uid, session), 'Residual QA answer')
                return
            if not (row and row['last_write_id'] == marker
                    and row['revision'] == before['revision'] + 1
                    and row['book'] == temporary):
                raise ConcurrentEdit('Concurrent edit. No overwrite attempted')
            owner.save(before['book'], row['revision'], restore_id)
            require(owner.read(owner.uid)['book'] == before['book']
                    and not owner.attempts(owner.uid, session),
                    'Restoration not confirmed')
            return
        except ConcurrentEdit:
            raise
        except Exception:
            if attempt == 2:
                raise Failure('Could not confirm QA restoration') from None
            time.sleep(2 ** attempt)


def verify(accounts):
    snapshots = [a.read(a.uid) for a in accounts]
    for owner, row in zip(accounts, snapshots):
        require(row and row['book']['user_id'] == owner.uid,
                'Both QA books must already exist and match their owners')
        require(isinstance(row['book']['attempts'], list), 'Malformed QA book')
    for owner, other, before in zip(accounts, reversed(accounts), snapshots):
        require(other.read(owner.uid) is None, 'Foreign book visible before probe')
        marker, session = str(uuid4()), 'qa-' + str(uuid4())
        answer = dict(session_id=session, item_signature=session,
                      competency_id='snd.tone_vs_noise', is_correct=True,
                      response_ms=400, hints_used=0, replays=0, tonality='C',
                      critical=False, cold_review=False, transfer=False,
                      created_at=datetime.now(timezone.utc).isoformat())
        original, rev = before['book'], before['revision']
        temporary = dict(original, attempts=original['attempts'] + [answer])
        try:
            require(owner.save(temporary, rev, marker) == rev + 1,
                    'Unexpected revision')
            require(owner.save(temporary, rev, marker) == rev + 1,
                    'Retry was not idempotent')
            require(owner.read(owner.uid)['book'] == temporary
                    and owner.attempts(owner.uid, session) == [session],
                    'Own answer missing or duplicated')
            require(other.read(owner.uid) is None
                    and not other.attempts(owner.uid, session),
                    'Foreign progress visible')
        finally:
            restore(owner, before, temporary, marker, session)
    for owner, row in zip(accounts, snapshots):
        require(owner.read(owner.uid)['book'] == row['book'],
                'Final comparison failed')


if __name__ == '__main__':
    try:
        host, key, users = client_config(os.environ)
        verify([Account(host, key, *user) for user in users])
    except Failure as error:
        sys.exit(str(error))
    except Exception as error:
        sys.exit(f'QA stopped: {type(error).__name__}')
    print('PASS: two owners, private books and answers, retry, both contents restored')
