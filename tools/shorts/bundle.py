import re,sys,subprocess,os,time
R=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'))+'/'; sys.path.insert(0,R+'tests'); import run_duels
rd=lambda n: open(R+'tests/'+n,encoding='utf-8').read()
def bundle(scene,out,fps=30):
    src=rd('duels.luau'); whole=rd('duels_all.luau'); boot=run_duels.boot(src)
    drv=rd("shots_driver.luau").replace("for i, e in ipairs(mine) do\n\t\t\t\te.nr = i","for i, e in ipairs(mine) do\n\t\t\t\te.nr = i",1).replace("\t\tfor _, e in ipairs(mine) do\n\t\t\ttable.insert(out, e)","\t\tfor _, e in ipairs(mine) do\n\t\t\te.gui = g.Name\n\t\t\ttable.insert(out, e)",1).replace("	for _, g in ipairs(guis) do\n		local p, z","	local NW = #out\n	for _, g in ipairs(guis) do\n		local p, z",1).replace("print(\"SHOT|\" .. enc({ tag = tag,","print(\"SHOT|\" .. enc({ tag = tag, nw = NW, info = INFO and INFO() or nil,",1)
    assert 'nw = NW' in drv and 'local NW' in drv
    head=re.split(r"(?m)^(?=scene\()",rd('shots_scenes.luau'))[0]
    body=whole[:len(whole)-len(src)]
    i=body.index("env.__STEP = function"); j=body.index("env.__service = service",i)
    body=body[:i]+body[i:j].replace("1 / 30","(FILMDT or 1 / 30)")+body[j:]
    open(out,'w').write(drv+"\n"+body+boot+"\ndo\n"+head+scene+"\nend\n")
if __name__=='__main__':
    subprocess.run([sys.executable,R+'tests/build_duels.py'],check=True,stdout=subprocess.DEVNULL)
    bundle(open(sys.argv[1]).read(),sys.argv[2])
