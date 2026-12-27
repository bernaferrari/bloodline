import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import {mkdtempSync, rmSync, writeFileSync, existsSync} from "node:fs";
import {tmpdir} from "node:os";
import {join, resolve} from "node:path";

const gg = resolve(process.argv[2] || "out/gg");
const home = mkdtempSync(join(tmpdir(), "blood test "));
const repo = join(home, "checkout");
const env = {...process.env, HOME: home, USERPROFILE: home, GIT_CONFIG_NOSYSTEM:"1", GIT_CONFIG_GLOBAL:process.platform === "win32" ? "NUL" : "/dev/null"};
function run(exe, args, input) {
    const p = spawnSync(exe, args, {cwd:home, env, encoding:"utf8", input, timeout:20000});
    assert.equal(p.status, 0, p.error?.message || p.stderr);
    return p.stdout.trim();
}
function mcp(flag, calls) {
    const init = {protocolVersion:"2025-06-18",clientInfo:{name:"test",version:"1"},capabilities:{}};
    const messages = [{method:"initialize",id:1,params:init},{method:"notifications/initialized"},{method:"tools/list",id:2},
        ...calls.map((params,i)=>({id:i+3,method:"tools/call",params}))];
    return run(gg, ["mcp",...flag],messages.map(x=>JSON.stringify({jsonrpc:"2.0",...x})).join("\n")+"\n").split("\n").map(x=>JSON.parse(x));
}
try {
    run("git",["init","-b","main",repo]);
    writeFileSync(join(repo,"one.txt"),"hello\n");
    const command = {commandId:"git.stage",files:["one.txt"]};
    const request = {kind:"run-command",executable:"touch",argv:["should-never-run"],cwd:".",scope:{repository:".",files:[]},network:{destinations:[]},git:{mutates:false,recovery:"none"},risk:{level:"medium",summary:"Test only"}};
    const git = {name:"request_git_operation",arguments:{repo,command}};
    const permission = {name:"request_agent_permission",arguments:{repo,request}};
    assert.equal(mcp([], [git])[2].error.code,-32602);
    const queued = JSON.parse(run(gg,["permission","request",repo,"--input",JSON.stringify(request),"--json"]));
    assert.equal(queued.status,"pending");
    const [,list,op,decision,status,denied] = mcp(["--requests"],[git,permission,{name:"agent_permission_status",arguments:{requestId:queued.requestId}},{...git,arguments:{repo,command:{...command,argv:["bad"]}}}]);
    assert.equal(list.result.tools.length,process.argv[3] === '--build-1' ? 11 : 13);
    assert(!list.result.tools.some(x=>/approve|execute|revoke/.test(x.name)));
    for (const item of [op,decision,status]) assert.equal(item.result.structuredContent?.status,"pending",JSON.stringify(item));
    assert.equal(denied.result.isError,true);
    assert.equal(JSON.parse(run(gg,["permission","status",op.result.structuredContent.requestId,"--json"])).status,"pending");
    assert.equal(run("git",["-C",repo,"ls-files"]),"");
    assert(!existsSync(join(repo,"should-never-run")) && !existsSync(join(home,"should-never-run")));
    console.log("CLI and MCP request contracts passed");
} finally {
    rmSync(home,{recursive:true,force:true});
}
