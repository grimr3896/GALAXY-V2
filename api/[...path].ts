import type {VercelRequest,VercelResponse} from "@vercel/node";
import auth from "../server/api-handlers/auth/[action]";
import employees from "../server/api-handlers/admin/employees";
import auditLogs from "../server/api-handlers/admin/audit-logs";
import settings from "../server/api-handlers/admin/settings";
import catalog from "../server/api-handlers/pos/catalog";
import checkout from "../server/api-handlers/pos/checkout";
import sales from "../server/api-handlers/pos/sales";
import voidSale from "../server/api-handlers/pos/sales/[id]/void";
import suspended from "../server/api-handlers/pos/suspended";
import categories from "../server/api-handlers/inventory/categories";
import products from "../server/api-handlers/inventory/products";
import stock from "../server/api-handlers/inventory/stock";
import movements from "../server/api-handlers/inventory/movements";
import bottles from "../server/api-handlers/inventory/bottles";
import openBottle from "../server/api-handlers/inventory/open-bottle";
import reconcile from "../server/api-handlers/inventory/reconcile";
import uploadImage from "../server/api-handlers/inventory/upload-image";
import reports from "../server/api-handlers/finance/reports";
import expenses from "../server/api-handlers/finance/expenses";
import cashups from "../server/api-handlers/finance/cashups";
import waiters from "../server/api-handlers/waiters";
import issuances from "../server/api-handlers/waiters/issuances";
import collections from "../server/api-handlers/waiters/collections";
import returns from "../server/api-handlers/waiters/returns";
import verifyReturn from "../server/api-handlers/waiters/returns/[id]";
import incidents from "../server/api-handlers/waiters/incidents";
import waiterDashboard from "../server/api-handlers/waiters/dashboard";

export default async function handler(req:VercelRequest,res:VercelResponse){
 const path=(Array.isArray(req.query.path)?req.query.path.join("/"):String(req.query.path||"")).replace(/^\/+|\/+$/g,"");
 const routes:Record<string,typeof auth>={
  "auth/session":auth,
  "admin/employees":employees,"admin/audit-logs":auditLogs,"admin/settings":settings,
  "pos/catalog":catalog,"pos/checkout":checkout,"pos/sales":sales,"pos/suspended":suspended,
  "inventory/categories":categories,"inventory/products":products,"inventory/stock":stock,"inventory/movements":movements,"inventory/bottles":bottles,"inventory/open-bottle":openBottle,"inventory/reconcile":reconcile,"inventory/upload-image":uploadImage,
  "finance/reports":reports,"finance/expenses":expenses,"finance/cashups":cashups,
  "waiters":waiters,"waiters/issuances":issuances,"waiters/collections":collections,"waiters/returns":returns,"waiters/incidents":incidents,"waiters/dashboard":waiterDashboard
 };
 if(path==="pos/sales"||path==="pos/sales/")return sales(req,res);
 const voidMatch=path.match(/^pos\/sales\/(\d+)\/void$/);if(voidMatch){req.query.id=voidMatch[1];return voidSale(req,res);}
 const returnMatch=path.match(/^waiters\/returns\/([0-9a-f-]+)$/i);if(returnMatch){req.query.id=returnMatch[1];return verifyReturn(req,res);}
 const action=routes[path];if(!action)return res.status(404).json({error:"API route not found",path});
 if(path.startsWith("auth/"))req.query.action=path.split("/")[1];
 return action(req,res);
}
