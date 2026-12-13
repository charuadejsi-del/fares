import {test} from 'node:test';
import assert from 'node:assert/strict';
import {moneyCents} from '../src/lib/smartInput.js';
import {changeOwnPassword} from '../src/lib/ownPassword.js';
test('currency including Arabic digits',()=>{assert.equal(moneyCents('١٢٫٥٠'),1250);assert.equal(moneyCents('12,50'),1250);assert.ok(Number.isNaN(moneyCents('1.001')));assert.ok(Number.isNaN(moneyCents('-2')));});
test('password update verifies account',async()=>{let writes=0;const auth={getUser:async()=>({data:{user:{id:'a',email:'a@example.com'}}}),signInWithPassword:async()=>({data:{user:{id:'a'}}}),getSession:async()=>({data:{session:{user:{id:'a'}}}}),updateUser:async()=>{writes++;return {data:{}};}};await assert.rejects(()=>changeOwnPassword(auth,'b','old','new-password-123','new-password-123'));assert.equal(writes,0);await changeOwnPassword(auth,'a','old','new-password-123','new-password-123');assert.equal(writes,1);});
