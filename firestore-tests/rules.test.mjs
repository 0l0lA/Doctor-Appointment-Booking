// Tests for firestore.rules (task T-023), run on the Firestore emulator:
//   cd firestore-tests && npm install
//   firebase emulators:exec --only firestore --project demo-medibook "npm --prefix firestore-tests test"
import { after, before, beforeEach, describe, test } from 'node:test';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  runTransaction,
  setDoc,
  updateDoc,
  where,
} from 'firebase/firestore';

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-medibook',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(() => env.cleanup());

const user = (role, status = 'active') => ({
  name: `Test ${role}`,
  email: `${role}@mail.com`,
  phoneNumber: '+962790000000',
  role,
  status,
  createdAt: new Date(),
});

const appt = (patientId, doctorId, status = 'pending') => ({
  patientId,
  doctorId,
  date: new Date(2027, 0, 10),
  time: '10:00',
  reason: '',
  status,
  createdAt: new Date(),
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, 'users/p1'), user('patient'));
    await setDoc(doc(db, 'users/p2'), user('patient'));
    await setDoc(doc(db, 'users/off'), user('patient', 'disabled'));
    await setDoc(doc(db, 'users/d1'), user('doctor'));
    await setDoc(doc(db, 'users/d2'), user('doctor'));
    await setDoc(doc(db, 'users/a1'), user('admin'));
    await setDoc(doc(db, 'patients/p1'), { userId: 'p1', city: 'Amman' });
    await setDoc(doc(db, 'doctors/d1'), { userId: 'd1', adminId: 'a1', bio: '', experienceYears: 5, fee: 20 });
    await setDoc(doc(db, 'availability/av1'), { doctorId: 'd1', dayOfWeek: 1, startTime: '09:00', endTime: '12:00', isActive: true });
    await setDoc(doc(db, 'appointments/x1'), appt('p1', 'd1'));
    await setDoc(doc(db, 'slots/d1_2027-01-10_10:00'), { appointmentId: 'x1', doctorId: 'd1', date: new Date(2027, 0, 10), time: '10:00' });
    await setDoc(doc(db, 'visits/v1'), { appointmentId: 'x1', reason: 'Check-up', doctorNotes: 'All normal' });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();
const guest = () => env.unauthenticatedContext().firestore();

describe('users', () => {
  test('patients read their own profile and doctors but cannot browse other patients', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'users/d1')));
    await assertFails(getDoc(doc(guest(), 'users/d1')));
    await assertSucceeds(getDoc(doc(as('p1'), 'users/p1')));
    await assertFails(getDoc(doc(as('p1'), 'users/p2')));
    await assertFails(getDocs(collection(as('p1'), 'users')));
    await assertSucceeds(getDoc(doc(as('d1'), 'users/p1')));
    await assertSucceeds(getDocs(collection(as('a1'), 'users')));
  });

  test('a new user registers as an active patient only', async () => {
    await assertSucceeds(setDoc(doc(as('new'), 'users/new'), user('patient')));
    await assertFails(setDoc(doc(as('new2'), 'users/new2'), user('admin')));
    await assertFails(setDoc(doc(as('new3'), 'users/new3'), user('doctor')));
    await assertFails(setDoc(doc(as('new4'), 'users/someone-else'), user('patient')));
  });

  test('a user edits their name and phone but not their role or status', async () => {
    await assertSucceeds(updateDoc(doc(as('p1'), 'users/p1'), { name: 'Lina', phoneNumber: '+962795550148' }));
    await assertFails(updateDoc(doc(as('p1'), 'users/p1'), { role: 'admin' }));
    await assertFails(updateDoc(doc(as('p1'), 'users/p1'), { status: 'disabled' }));
    await assertFails(updateDoc(doc(as('p1'), 'users/p2'), { name: 'X' }));
  });

  test('the admin makes doctors and deactivates accounts', async () => {
    await assertSucceeds(setDoc(doc(as('a1'), 'users/d9'), user('doctor')));
    await assertSucceeds(updateDoc(doc(as('a1'), 'users/p2'), { status: 'disabled' }));
  });

  test('a disabled account cannot edit itself', async () => {
    await assertFails(updateDoc(doc(as('off'), 'users/off'), { name: 'X' }));
  });
});

describe('patients and doctors', () => {
  test('a patient reads their own patient data, other patients do not', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'patients/p1')));
    await assertFails(getDoc(doc(as('p2'), 'patients/p1')));
    await assertSucceeds(getDoc(doc(as('d1'), 'patients/p1')));
  });

  test('a doctor edits bio, experience and fee only', async () => {
    await assertSucceeds(updateDoc(doc(as('d1'), 'doctors/d1'), { bio: 'Family doctor', fee: 25 }));
    await assertFails(updateDoc(doc(as('d1'), 'doctors/d1'), { adminId: 'x' }));
    await assertFails(updateDoc(doc(as('d2'), 'doctors/d1'), { fee: 1 }));
  });

  test('only the admin adds a doctor', async () => {
    const d = { userId: 'd2', adminId: 'a1', bio: '', experienceYears: 1, fee: 10 };
    await assertFails(setDoc(doc(as('p1'), 'doctors/d2'), d));
    await assertFails(setDoc(doc(as('d2'), 'doctors/d2'), d));
    await assertSucceeds(setDoc(doc(as('a1'), 'doctors/d2'), d));
  });
});

describe('availability', () => {
  test('a doctor writes only their own working hours', async () => {
    const p = { doctorId: 'd1', dayOfWeek: 2, startTime: '09:00', endTime: '12:00', isActive: true };
    await assertSucceeds(setDoc(doc(as('d1'), 'availability/av2'), p));
    await assertFails(setDoc(doc(as('d2'), 'availability/av3'), p));
    await assertFails(setDoc(doc(as('p1'), 'availability/av4'), p));
    await assertFails(deleteDoc(doc(as('d2'), 'availability/av1')));
    await assertSucceeds(getDoc(doc(as('p1'), 'availability/av1')));
  });
});

describe('appointments and slots', () => {
  test('a patient reads their own appointments only', async () => {
    await assertSucceeds(getDoc(doc(as('p1'), 'appointments/x1')));
    await assertFails(getDoc(doc(as('p2'), 'appointments/x1')));
    await assertSucceeds(getDoc(doc(as('d1'), 'appointments/x1')));
    await assertFails(getDoc(doc(as('d2'), 'appointments/x1')));
    await assertSucceeds(getDocs(query(collection(as('p1'), 'appointments'), where('patientId', '==', 'p1'))));
    await assertFails(getDocs(collection(as('p1'), 'appointments')));
  });

  test('any signed-in patient sees which times are taken', async () => {
    await assertSucceeds(getDocs(query(collection(as('p2'), 'slots'), where('doctorId', '==', 'd1'))));
  });

  test('a patient books for themselves with the slot lock', async () => {
    const db = as('p2');
    await assertSucceeds(runTransaction(db, async (tx) => {
      tx.set(doc(db, 'slots/d1_2027-01-10_11:00'), { appointmentId: 'x2', doctorId: 'd1', date: new Date(2027, 0, 10), time: '11:00' });
      tx.set(doc(db, 'appointments/x2'), { ...appt('p2', 'd1'), time: '11:00' });
    }));
  });

  test('a patient cannot book for someone else or as confirmed', async () => {
    await assertFails(setDoc(doc(as('p2'), 'appointments/x3'), appt('p1', 'd1')));
    await assertFails(setDoc(doc(as('p2'), 'appointments/x4'), appt('p2', 'd1', 'confirmed')));
    await assertFails(setDoc(doc(as('off'), 'appointments/x5'), appt('off', 'd1')));
  });

  test('a slot cannot be made for another patient\'s appointment', async () => {
    await assertFails(setDoc(doc(as('p2'), 'slots/d1_2027-01-10_12:00'), { appointmentId: 'x1', doctorId: 'd1', date: new Date(2027, 0, 10), time: '12:00' }));
  });

  test('a patient cancels but cannot confirm their appointment', async () => {
    await assertFails(updateDoc(doc(as('p1'), 'appointments/x1'), { status: 'confirmed' }));
    await assertSucceeds(updateDoc(doc(as('p1'), 'appointments/x1'), { status: 'cancelled' }));
    await assertFails(updateDoc(doc(as('p2'), 'appointments/x1'), { status: 'cancelled' }));
  });

  test('the doctor accepts, and frees the slot on reject', async () => {
    await assertSucceeds(updateDoc(doc(as('d1'), 'appointments/x1'), { status: 'confirmed' }));
    await assertFails(updateDoc(doc(as('d1'), 'appointments/x1'), { time: '12:00' }));
    await assertFails(updateDoc(doc(as('d2'), 'appointments/x1'), { status: 'rejected' }));
    await assertFails(deleteDoc(doc(as('p2'), 'slots/d1_2027-01-10_10:00')));
    await assertSucceeds(deleteDoc(doc(as('d1'), 'slots/d1_2027-01-10_10:00')));
  });

  test('two patients booking the same time at once: only one wins', async () => {
    const book = (uid, apptId) => {
      const db = as(uid);
      return runTransaction(db, async (tx) => {
        const slotRef = doc(db, 'slots/d1_2027-01-11_09:00');
        const slot = await tx.get(slotRef);
        if (slot.exists()) throw new Error('slot-taken');
        tx.set(slotRef, { appointmentId: apptId, doctorId: 'd1', date: new Date(2027, 0, 11), time: '09:00' });
        tx.set(doc(db, `appointments/${apptId}`), { ...appt(uid, 'd1'), date: new Date(2027, 0, 11), time: '09:00' });
      }).then(() => 'ok', () => 'taken');
    };

    const results = await Promise.all([book('p1', 'race1'), book('p2', 'race2')]);

    assert.deepEqual([...results].sort(), ['ok', 'taken']);
    await env.withSecurityRulesDisabled(async (ctx) => {
      const db = ctx.firestore();
      const booked = await getDocs(query(collection(db, 'appointments'), where('time', '==', '09:00')));
      assert.equal(booked.size, 1);
    });
  });

  test('the admin reads all appointments', async () => {
    await assertSucceeds(getDocs(collection(as('a1'), 'appointments')));
  });
});

describe('visits', () => {
  test('the doctor of the appointment writes the visit, the patient reads it', async () => {
    const v = { appointmentId: 'x1', reason: 'Check-up', doctorNotes: 'Rest' };
    await assertSucceeds(setDoc(doc(as('d1'), 'visits/v2'), v));
    await assertFails(setDoc(doc(as('d2'), 'visits/v3'), v));
    await assertFails(setDoc(doc(as('p1'), 'visits/v4'), v));
    await assertSucceeds(getDoc(doc(as('p1'), 'visits/v1')));
    await assertFails(getDoc(doc(as('p2'), 'visits/v1')));
  });
});
