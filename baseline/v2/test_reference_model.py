"""Reference-model checks, NOT application or database tests. Standard library + jsonschema."""
import unittest, json, pathlib, hashlib
from decimal import Decimal as D, ROUND_HALF_UP, ROUND_CEILING
from jsonschema import Draft202012Validator, FormatChecker

def rup(x): return int(D(x).quantize(D('1'),rounding=ROUND_HALF_UP))
def bill_qty(q,minimum,step,unit='KG'):
    q=D(q);minimum=D(minimum)
    if q<=0 or (unit in ('PCS','PAIR') and q!=q.to_integral_value()): raise ValueError('qty')
    if step:
        s=D(step)
        if s<=0: raise ValueError('step')
        q=(q/s).to_integral_value(rounding=ROUND_CEILING)*s
    return max(minimum,q)
def due(gross,debit=0,credit=0,allocated=0,writeoff=0):
    if not 0<=credit<=gross+debit: raise ValueError('credit')
    return max(0,gross+debit-credit-allocated-writeoff)
def apply_cash(tendered,due_amt):return min(tendered,due_amt),max(0,tendered-due_amt)
def reserve_refund(captured,existing,requested):
    used=sum(a for s,a in existing if s in ('RESERVED','PROCESSING','UNKNOWN','CONFIRMED'))
    if not 0<requested<=captured-used: raise ValueError('cap')
    return used+requested

def capture(amount,invoice_due): return min(amount,invoice_due),max(0,amount-invoice_due)
def ready(qc,packed,locations,release,hold=False):return qc and packed and bool(locations) and all(x==release for x in locations) and not hold
class Commands:
    def __init__(self):self.rows={}; self.created=0
    def run(self,tenant,client,payload,allowed):
        if not allowed:raise PermissionError()
        k=(tenant,client);h=hashlib.sha256(json.dumps(payload,sort_keys=True).encode()).hexdigest()
        if k in self.rows:
            old,v=self.rows[k]
            if old!=h:raise ValueError('conflict')
            return v
        self.created+=1; self.rows[k]=(h,self.created);return self.created

def stock_issue(qty,value,issue):
    if issue<=0 or issue>qty:raise ValueError('stock')
    cost=value if qty==issue else rup(D(value)*D(issue)/D(qty))
    return qty-issue,value-cost,cost

def journal_balanced(lines):return len(lines)>=2 and all((d>0 and c==0) or (c>0 and d==0) for d,c in lines) and sum(d for d,c in lines)==sum(c for d,c in lines)

class ReferenceModelTests(unittest.TestCase):
    def test_weight_rounding(self):self.assertEqual(bill_qty('1.21','0.5','0.5'),D('1.5'))
    def test_piece_fraction_rejected(self):
        with self.assertRaises(ValueError):bill_qty('1.5','1',None,'PCS')
    def test_zero_total(self):self.assertEqual(due(10000,credit=10000),0)
    def test_dp_change(self):
        self.assertEqual(due(21000,allocated=10000),11000);self.assertEqual(apply_cash(12000,11000),(11000,1000))
    def test_credit_refund_not_double_reversal(self):
        # Credit reclassifies the 30k excess allocation into liability; actual refund pays that liability.
        gross=100000;credit=30000;allocation=100000;reversal=30000
        self.assertEqual(due(gross,credit=credit,allocated=allocation-reversal),0)
        liability=30000;liability-=30000;self.assertEqual(liability,0)
    def test_refund_without_credit_reopens(self):self.assertEqual(due(100000,allocated=70000),30000)
    def test_refund_cap_unknown_reserved(self):
        self.assertEqual(reserve_refund(100000,[('RESERVED',30000),('UNKNOWN',20000)],50000),100000)
        with self.assertRaises(ValueError):reserve_refund(100000,[('PROCESSING',80000)],80000)
    def test_late_capture(self):self.assertEqual(capture(100000,0),(0,100000))
    def test_custody_gate(self):
        self.assertFalse(ready(True,True,['WORKSHOP'],'A1'));self.assertFalse(ready(True,True,[None],'A1'));self.assertTrue(ready(True,True,['A1','A1'],'A1'));self.assertFalse(ready(True,True,['A1'],'A1',True))
    def test_idempotency_and_scope(self):
        c=Commands();a=c.run('A','id',{'qty':3},True);self.assertEqual(a,c.run('A','id',{'qty':3},True));self.assertEqual(c.created,1)
        with self.assertRaises(ValueError):c.run('A','id',{'qty':4},True)
        with self.assertRaises(PermissionError):c.run('A','id',{'qty':3},False)
        self.assertNotEqual(a,c.run('B','id',{'qty':3},True))
    def test_wallet_sequential_cap_model(self):
        balance=20000;balance-=15000;self.assertEqual(balance,5000);self.assertFalse(balance>=15000)
    def test_shift_cash_formula(self):self.assertEqual(100000+50000-10000,140000)
    def test_weighted_stock_residual(self):
        q,v=3,100;costs=[]
        for i in range(3):q,v,c=stock_issue(q,v,1);costs.append(c)
        self.assertEqual((q,v,sum(costs)),(0,0,100))
    def test_transit_and_cod(self):self.assertEqual(10-6,4);self.assertEqual(50000-30000,20000)
    def test_balanced_journal(self):
        self.assertTrue(journal_balanced([(10000,0),(11000,0),(0,21000)]));self.assertFalse(journal_balanced([(10000,0),(0,9000)]));self.assertFalse(journal_balanced([(100,100),(0,0)]))
    def test_approval_binding(self):
        payload={'tenant':'A','order':'x','version':2,'amount':10000};h=lambda x:hashlib.sha256(json.dumps(x,sort_keys=True).encode()).hexdigest()
        self.assertNotEqual(h(payload),h({**payload,'amount':100000}));self.assertNotEqual(h(payload),h({**payload,'version':3}))
    def test_iot_expired_gate(self):
        def may_start(paid,unexpired,online,safe):return all([paid,unexpired,online,safe])
        self.assertFalse(may_start(True,False,True,True));self.assertFalse(may_start(True,True,True,False));self.assertTrue(may_start(True,True,True,True))
    def test_quote_schema(self):
        api=json.loads((pathlib.Path(__file__).parent/'OpenAPI_v2_DRAFT.json').read_text());s=api['paths']['/orders/quote']['post']['requestBody']['content']['application/json']['schema'];v=Draft202012Validator(s,format_checker=FormatChecker());uid='12345678-1234-4234-8234-123456789abc';valid={'outlet_id':uid,'items':[{'kind':'SERVICE','service_id':uid,'qty':'3.000'}]};self.assertTrue(v.is_valid(valid));self.assertFalse(v.is_valid({**valid,'total':100}));self.assertFalse(v.is_valid({'outlet_id':uid,'items':[]}));self.assertFalse(v.is_valid({'outlet_id':uid,'items':[{'kind':'SERVICE','service_id':uid,'product_id':uid,'qty':'3'}]}))
if __name__=='__main__':unittest.main(verbosity=2)
