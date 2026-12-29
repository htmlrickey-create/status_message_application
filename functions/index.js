const {setGlobalOptions} = require("firebase-functions");
const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {initializeApp} = require("firebase-admin/app");
const {getFirestore, FieldValue} = require("firebase-admin/firestore");
const crypto = require("crypto");

initializeApp();

const db = getFirestore();

setGlobalOptions({
  maxInstances: 10,
  region: "asia-northeast1",
});

const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

function requireUid(request) {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "ログインしてください。");
  }
  return request.auth.uid;
}

function generateJoinCode() {
  const randomPart = () => {
    let result = "";
    for (let i = 0; i < 4; i++) {
      result += CODE_CHARS[crypto.randomInt(CODE_CHARS.length)];
    }
    return result;
  };
  return `TR-${randomPart()}-${randomPart()}`;
}

function hashCode(code) {
  return crypto.createHash("sha256").update(code).digest("hex");
}

async function ensureCreatorJoinCode(companyId, creatorUid) {
  const secretRef = db.collection("companySecrets").doc(companyId);

  for (let attempt = 0; attempt < 5; attempt++) {
    const code = generateJoinCode();
    const codeRef = db.collection("joinCodes").doc(hashCode(code));

    const result = await db.runTransaction(async (transaction) => {
      const secretSnapshot = await transaction.get(secretRef);
      if (secretSnapshot.exists) {
        const savedCode = secretSnapshot.data().code;
        if (typeof savedCode !== "string" || savedCode.length === 0) {
          throw new HttpsError("internal", "保存済みコードを読み取れません。");
        }
        return {code: savedCode};
      }

      const codeSnapshot = await transaction.get(codeRef);
      if (codeSnapshot.exists) {
        return {collision: true};
      }

      transaction.create(codeRef, {
        companyId: companyId,
        createdBy: creatorUid,
        createdAt: FieldValue.serverTimestamp(),
        isActive: true,
      });
      transaction.create(secretRef, {
        code: code,
        createdBy: creatorUid,
        createdAt: FieldValue.serverTimestamp(),
      });
      return {code: code};
    });

    if (result.code) return result.code;
  }

  throw new HttpsError("internal", "参加コードを発行できませんでした。");
}

exports.createCompany = onCall(async (request) => {
  const uid = requireUid(request);
  const companyName = typeof request.data?.companyName === "string" ?
    request.data.companyName.trim() : "";

  if (companyName.length < 1 || companyName.length > 50) {
    throw new HttpsError(
        "invalid-argument",
        "グループ名は1〜50文字で入力してください。",
    );
  }

  const userRef = db.collection("users").doc(uid);

  for (let attempt = 0; attempt < 5; attempt++) {
    const companyRef = db.collection("companies").doc();
    const memberRef = companyRef.collection("members").doc(uid);
    const secretRef = db.collection("companySecrets").doc(companyRef.id);
    const code = generateJoinCode();
    const codeRef = db.collection("joinCodes").doc(hashCode(code));

    const created = await db.runTransaction(async (transaction) => {
      const userSnapshot = await transaction.get(userRef);
      const codeSnapshot = await transaction.get(codeRef);

      if (userSnapshot.exists && userSnapshot.data().companyId) {
        throw new HttpsError(
            "failed-precondition",
            "すでにグループに参加しています。",
        );
      }
      if (codeSnapshot.exists) return false;

      transaction.create(companyRef, {
        companyName: companyName,
        createdAt: FieldValue.serverTimestamp(),
        createdBy: uid,
      });
      transaction.create(memberRef, {
        role: "ADMIN",
        joinedAt: FieldValue.serverTimestamp(),
      });
      transaction.create(codeRef, {
        companyId: companyRef.id,
        createdBy: uid,
        createdAt: FieldValue.serverTimestamp(),
        isActive: true,
      });
      transaction.create(secretRef, {
        code: code,
        createdBy: uid,
        createdAt: FieldValue.serverTimestamp(),
      });
      transaction.set(userRef, {companyId: companyRef.id}, {merge: true});
      return true;
    });

    if (created) {
      return {
        success: true,
        companyId: companyRef.id,
        companyName: companyName,
        code: code,
      };
    }
  }

  throw new HttpsError("internal", "参加コードを発行できませんでした。");
});

exports.createJoinCode = onCall(async (request) => {
  const uid = requireUid(request);
  const userSnapshot = await db.collection("users").doc(uid).get();
  const companyId = userSnapshot.data()?.companyId;
  if (!companyId) {
    throw new HttpsError("failed-precondition", "グループに参加していません。");
  }

  const companySnapshot = await db.collection("companies").doc(companyId).get();
  if (!companySnapshot.exists || companySnapshot.data().createdBy !== uid) {
    throw new HttpsError(
        "permission-denied",
        "グループを作成した人だけがコードを取得できます。",
    );
  }

  return {
    success: true,
    code: await ensureCreatorJoinCode(companyId, uid),
  };
});

exports.getMyCompanyInfo = onCall(async (request) => {
  const uid = requireUid(request);
  const userSnapshot = await db.collection("users").doc(uid).get();
  const companyId = userSnapshot.data()?.companyId;
  if (!companyId) {
    throw new HttpsError("failed-precondition", "グループに参加していません。");
  }

  const companyRef = db.collection("companies").doc(companyId);
  const memberRef = companyRef.collection("members").doc(uid);
  const [companySnapshot, memberSnapshot] = await Promise.all([
    companyRef.get(),
    memberRef.get(),
  ]);

  if (!companySnapshot.exists || !memberSnapshot.exists) {
    throw new HttpsError("not-found", "グループ情報が見つかりません。");
  }

  const company = companySnapshot.data();
  const isCreator = company.createdBy === uid;
  const code = isCreator ?
    await ensureCreatorJoinCode(companyId, uid) : null;

  return {
    companyId: companyId,
    companyName: company.companyName,
    joinCode: code,
    isCreator: isCreator,
  };
});

exports.joinCompany = onCall(async (request) => {
  const uid = requireUid(request);
  const code = typeof request.data?.code === "string" ?
    request.data.code.trim().toUpperCase() : "";

  if (!/^TR-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}$/.test(code)) {
    throw new HttpsError("invalid-argument", "参加コードの形式が正しくありません。");
  }

  const codeRef = db.collection("joinCodes").doc(hashCode(code));
  const userRef = db.collection("users").doc(uid);

  const result = await db.runTransaction(async (transaction) => {
    const codeSnapshot = await transaction.get(codeRef);
    if (!codeSnapshot.exists || codeSnapshot.data().isActive !== true) {
      throw new HttpsError("not-found", "参加コードが見つかりません。");
    }

    const companyId = codeSnapshot.data().companyId;
    const companyRef = db.collection("companies").doc(companyId);
    const memberRef = companyRef.collection("members").doc(uid);
    const [companySnapshot, userSnapshot, memberSnapshot] = await Promise.all([
      transaction.get(companyRef),
      transaction.get(userRef),
      transaction.get(memberRef),
    ]);

    if (!companySnapshot.exists) {
      throw new HttpsError("not-found", "グループが見つかりません。");
    }

    const currentCompanyId = userSnapshot.data()?.companyId;
    if (currentCompanyId && currentCompanyId !== companyId) {
      throw new HttpsError(
          "failed-precondition",
          "すでに別のグループに参加しています。",
      );
    }

    if (!memberSnapshot.exists) {
      transaction.create(memberRef, {
        role: "MEMBER",
        joinedAt: FieldValue.serverTimestamp(),
      });
    }
    transaction.set(userRef, {companyId: companyId}, {merge: true});

    return {
      companyId: companyId,
      companyName: companySnapshot.data().companyName,
    };
  });

  return {
    success: true,
    companyId: result.companyId,
    companyName: result.companyName,
  };
});
