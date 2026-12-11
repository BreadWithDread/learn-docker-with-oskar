const { WebSocketServer } = require("ws");
const wss = new WebSocketServer({ port: 3000 });

wss.on("connection", (ws) => {console.log('Ansluten. Antal:', wss.clients.size);
ws.on('close', () => console.log('Frånkopplad. Antal:', wss.clients.size));
    ws.on("message", (data) => {
        for(const c of wss.clients) {
            if(c.readyState === 1 ) c.send(data.toString())
        }
    });
});

console.log("Chattserver körs på port 3000");

const historik = [];

wss.on('connection', (ws) => {
  historik.forEach((m) => ws.send(m));
  ws.on('message', (data) => {
    const text = data.toString();
    historik.push(text);
    if (historik.length > 20) historik.shift();
    for (const c of wss.clients) {
      if (c.readyState === 1) c.send(text);
    }
  });
});