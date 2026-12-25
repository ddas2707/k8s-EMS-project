
FROM nginx:alpine

# Copy all frontend files into Nginx web directory
COPY . /usr/share/nginx/html/

# Copy Nginx configuration
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

